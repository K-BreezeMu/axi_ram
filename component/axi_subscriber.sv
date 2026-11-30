class axi_subscriber extends uvm_subscriber #(axi_transaction);
  `uvm_component_utils(axi_subscriber)

  bit cov_enable = 1'b1;

  // 统计计数
  int unsigned n_wr_tr, n_rd_tr, n_wr_beat, n_rd_beat;

  // 用于追踪读写切换与“写后读（RAW）”状态
  bit        has_prev_tr;
  bit        prev_is_wr;
  bit        has_wr_addr;
  bit [15:0] last_wr_addr;

  // ---------------------------------------------------------------- helpers
  // 节拍位置编码：0=单拍, 1=首拍, 2=中间拍, 3=尾拍
  static function int beat_pos(int idx, bit [7:0] len);
    if (len == 8'd0)       return 0;
    if (idx == 0)          return 1;
    if (idx == int'(len))  return 3;
    return 2;
  endfunction

  // ---------------------------------------------------------------- cg_trans (VP-01, VP-02, VP-04)
  covergroup cg_trans with function sample(bit is_wr, bit [15:0] addr,
                                         bit [7:0] len, bit [2:0] size,
                                         bit [1:0] burst);
    option.per_instance = 1;
    option.name         = "cg_trans";

    cp_dir: coverpoint is_wr {
      bins wr = {1'b1};
      bins rd = {1'b0};
    }

    cp_addr: coverpoint addr {
      bins zero = {16'h0000};
      bins low  = {[16'h0001 : 16'h3FFF]};
      bins mid  = {[16'h4000 : 16'hBFFE]};
      bins high = {16'hFFFF};
      option.auto_bin_max = 0;
    }

    cp_align: coverpoint addr[1:0] {
      bins off_0 = {2'd0};
      bins off_1 = {2'd1};
      bins off_2 = {2'd2};
      bins off_3 = {2'd3};
    }

    cp_len: coverpoint len {
      bins single = {8'd0};
      bins short_b = {[8'd1  : 8'd3]};
      bins mid_b   = {[8'd4  : 8'd15]};
      bins long_b  = {[8'd16 : 8'd255]};
    }

    // 32-bit 总线（STRB_WIDTH=4）下，size 0/1/2 为常规位宽；若发 >2 则观察 DUT 钳位行为
    cp_size: coverpoint size {
      bins b1    = {3'd0};
      bins b2    = {3'd1};
      bins b4    = {3'd2};
      bins clamp = {[3'd3 : 3'd7]};
    }

    cp_burst: coverpoint burst {
      bins fixed = {2'b00};
      bins incr  = {2'b01};
  
    }

    // 控制交叉规模，只盯最核心的“方向 × 突发长度”
    cx_dir_len: cross cp_dir, cp_len;
  endgroup

  // ---------------------------------------------------------------- cg_wdata (VP-03)
  covergroup cg_wdata with function sample(bit [3:0] strb, bit [31:0] data, int pos);
    option.per_instance = 1;
    option.name         = "cg_wdata";

    cp_strb: coverpoint strb {
      bins none  = {4'b0000};
      bins all_b = {4'b1111};
      bins b0    = {4'b0001};
      bins b1    = {4'b0010};
      bins b2    = {4'b0100};
      bins b3    = {4'b1000};
      bins other = default;
    }

    cp_pos: coverpoint pos {
      bins single = {0};
      bins first  = {1};
      bins mid    = {2};
      bins last   = {3};
    }

    cp_data: coverpoint data {
      bins zero = {32'h0000_0000};
      bins ones = {32'hFFFF_FFFF};
      bins alt0 = {32'h5555_5555};
      bins alt1 = {32'hAAAA_AAAA};
      bins rand_val = default;
    }
  endgroup

  // ---------------------------------------------------------------- cg_resp (VP-06)
  covergroup cg_resp with function sample(bit [1:0] bresp, bit [1:0] rresp, bit is_wr);
    option.per_instance = 1;
    option.name         = "cg_resp";

    cp_bresp: coverpoint bresp iff (is_wr) {
      bins okay = {2'b00};
    }

    cp_rresp: coverpoint rresp iff (!is_wr) {
      bins okay = {2'b00};
    }
  endgroup

  // ---------------------------------------------------------------- cg_seq (VP-05)
  covergroup cg_seq with function sample(bit cur_wr, bit prev_wr, bit has_prev, bit raw_hit);
    option.per_instance = 1;
    option.name         = "cg_seq";

    cp_cur: coverpoint cur_wr iff (has_prev) {
      bins wr = {1'b1};
      bins rd = {1'b0};
    }

    cp_prev: coverpoint prev_wr iff (has_prev) {
      bins wr = {1'b1};
      bins rd = {1'b0};
    }

    cx_dir_switch: cross cp_prev, cp_cur;

    cp_raw: coverpoint raw_hit {
      bins hit  = {1'b1};
      bins miss = {1'b0};
    }
  endgroup

  // ---------------------------------------------------------------- ctor & build
  function new(string name = "axi_subscriber", uvm_component parent = null);
    super.new(name, parent);
    cg_trans = new();
    cg_wdata = new();
    cg_resp  = new();
    cg_seq   = new();
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(bit)::get(this, "", "cov_enable", cov_enable)) begin
      cov_enable = 1'b1;
    end
  endfunction

  // ---------------------------------------------------------------- write
  virtual function void write(axi_transaction t);
    bit        raw_hit;
    bit [15:0] cur_addr;
    bit [3:0]  cur_strb;
    bit [31:0] cur_data;

    if (t == null || !cov_enable) return;

    if (t.is_write) begin
      cur_addr = t.awaddr;
      n_wr_tr++;
      n_wr_beat += t.wdata.size();

      cg_trans.sample(1'b1, t.awaddr, t.awlen, t.awsize, t.awburst);

      foreach (t.wdata[i]) begin
        cur_data = t.wdata[i];
        cur_strb = (i < t.wstrb.size()) ? t.wstrb[i] : 4'h0;
        cg_wdata.sample(cur_strb, cur_data, beat_pos(i, t.awlen));
      end

      cg_resp.sample(t.bresp, 2'b00, 1'b1);

      // 记录最近一次写入的字地址（32-bit 对齐字地址），用于后续检测 RAW
      last_wr_addr = {t.awaddr[15:2], 2'b00};
      has_wr_addr  = 1'b1;
      raw_hit      = 1'b0;
    end
    else begin
      cur_addr = t.araddr;
      n_rd_tr++;
      n_rd_beat += t.rdata.size();

      cg_trans.sample(1'b0, t.araddr, t.arlen, t.arsize, t.arburst);
      cg_resp.sample(2'b00, t.rresp, 1'b0);

      // 读事务：若此前有过写操作且命中同一 32-bit 字地址，计为一次 RAW 场景
      raw_hit = has_wr_addr && ({t.araddr[15:2], 2'b00} == last_wr_addr);
    end

    cg_seq.sample(t.is_write, prev_is_wr, has_prev_tr, raw_hit);

    has_prev_tr = 1'b1;
    prev_is_wr  = t.is_write;
  endfunction

  // ---------------------------------------------------------------- report
  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("COV", "================ AXI RAM Coverage ================", UVM_LOW)
    `uvm_info("COV", $sformatf("Transactions: wr=%0d rd=%0d | Beats: wr=%0d rd=%0d",
              n_wr_tr, n_rd_tr, n_wr_beat, n_rd_beat), UVM_LOW)
    `uvm_info("COV", $sformatf("cg_trans : %6.2f%%", cg_trans.get_inst_coverage()), UVM_LOW)
    `uvm_info("COV", $sformatf("cg_wdata : %6.2f%%", cg_wdata.get_inst_coverage()), UVM_LOW)
    `uvm_info("COV", $sformatf("cg_resp  : %6.2f%%", cg_resp.get_inst_coverage()),  UVM_LOW)
    `uvm_info("COV", $sformatf("cg_seq   : %6.2f%%", cg_seq.get_inst_coverage()),   UVM_LOW)
    `uvm_info("COV", "==================================================", UVM_LOW)
  endfunction
endclass







		
		
