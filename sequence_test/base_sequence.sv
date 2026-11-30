class base_sequence extends uvm_sequence #(axi_transaction);
	`uvm_object_utils(base_sequence)

	function new(string name = "base_sequence");
		super.new(name);
	endfunction

	virtual task write(bit [7:0] id, bit [15:0] awaddr, bit [7:0] awlen,
	                   bit [2:0] awsize, bit [1:0] awburst,
	                   bit [3:0] wstrb[$], bit [31:0] wdata[$]);
		axi_transaction tr;
		tr = axi_transaction::type_id::create("tr");
		start_item(tr);
		tr.is_write = 1'b1;
		tr.id       = id;
		tr.awaddr   = awaddr;
		tr.awlen    = awlen;
		tr.awsize   = awsize;
		tr.awburst  = awburst;
		tr.wdata    = wdata;
		tr.wstrb    = wstrb;
		finish_item(tr);
	endtask

	virtual task read(bit [7:0] id, bit [15:0] araddr, bit [7:0] arlen,
	                  bit [2:0] arsize, bit [1:0] arburst);
		axi_transaction tr;
		tr = axi_transaction::type_id::create("tr");
		start_item(tr);
		tr.is_write = 1'b0;
		tr.id       = id;
		tr.araddr   = araddr;
		tr.arlen    = arlen;
		tr.arsize   = arsize;
		tr.arburst  = arburst;
		finish_item(tr);
	endtask

	virtual task reset();
		axi_transaction tr;
		tr = axi_transaction::type_id::create("tr");
		start_item(tr);
		tr.resetn = 1'b1;
		finish_item(tr);
	endtask

	function bit [3:0] calc_wstrb(bit [15:0] addr, bit [2:0] size);
		int start_lane;
		int num_bytes;
		bit [3:0] strb;

		start_lane = addr % 4;
		num_bytes  = 1 << size;
		strb       = 4'b0000;

		for (int i = 0; i < num_bytes; i++) begin
			if ((start_lane + i) < 4) strb[start_lane + i] = 1'b1;
		end
		return strb;
	endfunction

	function bit [15:0] calc_addr(bit [15:0] base_addr, int beat,
	                              bit [2:0] size, bit [1:0] burst);
		if (burst == 2'b00) return base_addr;
		return base_addr + (beat * (1 << size));
	endfunction

	// strb_policy: 0 = full window, 1 = sparse inside window, 2 = zero strobe
	// data_mode  : 0 = random, 1 = addr based, 2 = 0/FF/AA/55 rotation
	virtual function void mk_burst(bit [15:0] addr, bit [7:0] len, bit [2:0] size,
	                               bit [1:0] burst, int strb_policy, int data_mode,
	                               ref bit [31:0] wdata[$], ref bit [3:0] wstrb[$]);
		wdata.delete();
		wstrb.delete();

		for (int i = 0; i <= len; i++) begin
			bit [15:0] a;
			bit [3:0]  win, s;
			bit [31:0] d;

			a   = calc_addr(addr, i, size, burst);
			win = calc_wstrb(a, size);

			case (strb_policy)
				0:       s = win;
				1:       s = win & ($urandom_range(0, 15) & 4'hF);
				2:       s = 4'h0;
				default: s = win;
			endcase

			case (data_mode)
				0:       d = $urandom();
				1:       d = {16'h0000, a} + i;
				2: begin
					case (i % 4)
						0:       d = 32'h0000_0000;
						1:       d = 32'hFFFF_FFFF;
						2:       d = 32'hAAAA_AAAA;
						default: d = 32'h5555_5555;
					endcase
				end
				default: d = $urandom();
			endcase

			wdata.push_back(d);
			wstrb.push_back(s);
		end
	endfunction

	virtual task send_write(bit [7:0] id, bit [15:0] addr, bit [7:0] len,
	                        bit [2:0] size, bit [1:0] burst,
	                        int strb_policy = 0, int data_mode = 0);
		bit [31:0] wdata[$];
		bit [3:0]  wstrb[$];
		mk_burst(addr, len, size, burst, strb_policy, data_mode, wdata, wstrb);
		write(id, addr, len, size, burst, wstrb, wdata);
	endtask

endclass

		 
