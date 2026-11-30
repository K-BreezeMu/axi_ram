class err_sequence extends base_sequence;
	`uvm_object_utils(err_sequence)

	function new(string name = "err_sequence");
		super.new(name);
	endfunction

	task body();
		bit [31:0] wdata[$];
		bit [3:0]  wstrb[$];

		reset();

		// 4 byte transfer at an odd offset
		send_write(8'h20, 16'h1002, 8'd3, 3'd2, 2'b01, 0, 2);
		#10;
		read(8'h20, 16'h1002, 8'd3, 3'd2, 2'b01);
		#20;

		// 2 byte transfer at an odd address
		send_write(8'h21, 16'h1001, 8'd1, 3'd1, 2'b01, 0, 2);
		#10;
		read(8'h21, 16'h1001, 8'd1, 3'd1, 2'b01);
		#20;

		// strobe outside the byte window
		wdata.delete();
		wstrb.delete();
		wdata.push_back(32'hDEAD_BEEF);
		wstrb.push_back(4'b1111);
		write(8'h22, 16'h2000, 8'd0, 3'd0, 2'b01, wstrb, wdata);
		#10;
		read(8'h22, 16'h2000, 8'd0, 3'd2, 2'b01);
		#20;
	endtask

endclass
