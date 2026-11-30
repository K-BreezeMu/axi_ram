class random_sequence extends base_sequence;
	`uvm_object_utils(random_sequence)

	rand bit [15:0] r_addr;
	rand bit [7:0]  r_len;
	rand bit [2:0]  r_size;
	rand bit [1:0]  r_burst;
	rand bit [7:0]  r_id;
	rand int        r_strb_policy;
	rand int        r_data_mode;
	rand int        r_kind;          // 0 normal, 1 end on 4K wall, 2 max length

	int unsigned num_loops = 200;

	constraint c_cfg {
		r_burst dist {2'b00 := 30, 2'b01 := 70};

		r_size  dist {3'd0 := 30, 3'd1 := 40, 3'd2 := 30};

		r_len   dist {
			8'd0    := 8,
			8'd1    := 8,
			8'd3    := 10,
			8'd7    := 12,
			8'd15   := 12,
			8'd255  := 5,
			[8'd2  : 8'd2]   := 5,
			[8'd4  : 8'd6]   := 10,
			[8'd8  : 8'd14]  := 10,
			[8'd16 : 8'd254] := 10
		};

		r_id          dist {8'h00 := 10, 8'hFF := 10, [8'h01 : 8'hFE] := 80};
		r_strb_policy dist {0 := 80, 1 := 15, 2 := 5};
		r_data_mode   dist {0 := 70, 1 := 15, 2 := 15};
		r_kind        dist {0 := 85, 1 := 10, 2 := 5};

		if (r_size == 3'd2) { r_addr[1:0] == 2'b00; }
		if (r_size == 3'd1) { r_addr[0]   == 1'b0;  }

		int'(r_addr) + ((int'(r_len) + 1) * (1 << r_size)) <= 65536;
		(int'(r_addr) % 4096) + ((int'(r_len) + 1) * (1 << r_size)) <= 4096;

		solve r_size before r_len;
		solve r_size before r_addr;
		solve r_len  before r_addr;
	}

	function new(string name = "random_sequence");
		super.new(name);
	endfunction

	task body();
		bit [15:0] a;
		int        bytes;
		int        wall;

		reset();

		repeat (num_loops) begin
			if (!randomize())
				`uvm_fatal("SEQ", "randomize failed")

			bytes = (int'(r_len) + 1) * (1 << r_size);
			a     = r_addr;

			if (r_kind == 1) begin
				wall = (int'(a) / 4096 + 1) * 4096;
				if ((wall - bytes) < 0) wall = 4096;
				a = wall - bytes;
			end
			else if (r_kind == 2) begin
				r_len = 8'd255;
				a     = 16'h0000;
			end

			send_write(r_id, a, r_len, r_size, r_burst, r_strb_policy, r_data_mode);
			#5;
			read(r_id, a, r_len, r_size, r_burst);
			#5;
		end
	endtask

endclass
