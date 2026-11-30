class boundary_test extends base_sequence_test;
	`uvm_component_utils(boundary_test)

	function new(string name = "boundary_test", uvm_component parent);
		super.new(name, parent);
	endfunction

	virtual task run_phase(uvm_phase phase);
		boundary_sequence seq;

		phase.raise_objection(this);

		seq = boundary_sequence::type_id::create("seq");
		seq.start(env.agent.sequencer);

		#1000;
		phase.drop_objection(this);
	endtask
endclass
