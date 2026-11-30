class err_test extends base_sequence_test;
	`uvm_component_utils(err_test)

	function new(string name = "err_test", uvm_component parent);
		super.new(name, parent);
	endfunction

	// out-of-spec stimulus: functional coverage must be off
	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);
		uvm_config_db#(bit)::set(this, "*", "cov_enable", 1'b0);
	endfunction

	virtual task run_phase(uvm_phase phase);
		err_sequence seq;

		phase.raise_objection(this);

		seq = err_sequence::type_id::create("seq");
		seq.start(env.agent.sequencer);

		#1000;
		phase.drop_objection(this);
	endtask
endclass
