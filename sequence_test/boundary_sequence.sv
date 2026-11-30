class boundary_sequence extends base_sequence;
	`uvm_object_utils(boundary_sequence)

	function new(string name = "boundary_sequence");
		super.new(name);
	endfunction

	task body();
		reset();

		// bytes = 4, far from wall, address 0
		send_write(8'h10, 16'h0000, 8'd0, 3'd2, 2'b01, 0, 2);
		#10;
		read(8'h10, 16'h0000, 8'd0, 3'd2, 2'b01);
		#20;

		// ends exactly on 4K wall
		send_write(8'h11, 16'h0FFC, 8'd0, 3'd2, 2'b01, 0, 2);
		#10;
		read(8'h11, 16'h0FFC, 8'd0, 3'd2, 2'b01);
		#20;

		// slack = 4
		send_write(8'h12, 16'h0FF8, 8'd0, 3'd2, 2'b01, 0, 2);
		#10;
		read(8'h12, 16'h0FF8, 8'd0, 3'd2, 2'b01);
		#20;

		// 2 byte transfer ending on wall
		send_write(8'h13, 16'h0FFE, 8'd0, 3'd1, 2'b01, 0, 2);
		#10;
		read(8'h13, 16'h0FFE, 8'd0, 3'd1, 2'b01);
		#20;

		// 1 byte at lane 3, ending on wall
		send_write(8'h14, 16'h0FFF, 8'd0, 3'd0, 2'b01, 0, 2);
		#10;
		read(8'h14, 16'h0FFF, 8'd0, 3'd0, 2'b01);
		#20;

		// 1024 bytes ending exactly on wall
		send_write(8'h15, 16'h0C00, 8'd255, 3'd2, 2'b01, 0, 2);
		#50;
		read(8'h15, 16'h0C00, 8'd255, 3'd2, 2'b01);
		#50;

		// last word of memory
		send_write(8'h16, 16'hFFFC, 8'd0, 3'd2, 2'b01, 0, 2);
		#10;
		read(8'h16, 16'hFFFC, 8'd0, 3'd2, 2'b01);
		#20;

		// last three bytes of memory
		send_write(8'h17, 16'hFFFD, 8'd2, 3'd0, 2'b01, 0, 2);
		#10;
		read(8'h17, 16'hFFFD, 8'd2, 3'd0, 2'b01);
		#20;

		// all four byte lanes at a low address
		send_write(8'h18, 16'h0000, 8'd3, 3'd0, 2'b01, 0, 2);
		#10;
		read(8'h18, 16'h0000, 8'd3, 3'd0, 2'b01);
		#20;

		// FIXED mode, same word four times
		send_write(8'h19, 16'h1000, 8'd3, 3'd2, 2'b00, 0, 2);
		#10;
		read(8'h19, 16'h1000, 8'd3, 3'd2, 2'b00);
		#20;
	endtask

endclass
