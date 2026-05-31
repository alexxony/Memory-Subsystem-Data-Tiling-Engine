module sram_sp (
	clk,
	i_ce,
	i_we,
	i_addr,
	i_wdata,
	o_rdata
);
	parameter signed [31:0] DEPTH = 65536;
	parameter signed [31:0] WIDTH = 8;
	input wire clk;
	input wire i_ce;
	input wire i_we;
	input wire [$clog2(DEPTH) - 1:0] i_addr;
	input wire [WIDTH - 1:0] i_wdata;
	output reg [WIDTH - 1:0] o_rdata;
	localparam signed [31:0] L_ADDR_W = $clog2(DEPTH);
	reg [WIDTH - 1:0] mem [0:DEPTH - 1];
	always @(posedge clk)
		if (i_ce) begin
			if (i_we) begin
				mem[i_addr] <= i_wdata;
				o_rdata <= 1'sb0;
			end
			else
				o_rdata <= mem[i_addr];
		end
endmodule
module sync_reset (
	clk,
	i_async_rst_n,
	o_sync_rst_n
);
	parameter signed [31:0] STAGES = 4;
	input wire clk;
	input wire i_async_rst_n;
	output wire o_sync_rst_n;
	reg [STAGES - 1:0] sync_chain;
	always @(posedge clk or negedge i_async_rst_n)
		if (!i_async_rst_n)
			sync_chain <= 1'sb0;
		else
			sync_chain <= {sync_chain[STAGES - 2:0], 1'b1};
	assign o_sync_rst_n = sync_chain[STAGES - 1];
endmodule
module apb_regfile (
	clk,
	rst_n,
	i_psel,
	i_penable,
	i_pwrite,
	i_paddr,
	i_pwdata,
	o_prdata,
	o_pready,
	i_configure_pulse,
	i_tile_busy,
	i_status_done,
	i_status_error,
	i_status_buffer_idx,
	o_ctrl_enable,
	o_ctrl_tile_start,
	o_ctrl_irq_en,
	o_mode_dataflow,
	o_tile_M,
	o_tile_N,
	o_tile_K,
	o_tile_batch,
	o_act_base,
	o_act_stride_m,
	o_act_stride_k,
	o_act_stride_batch,
	o_wgt_base,
	o_wgt_stride_k,
	o_wgt_stride_n,
	o_wgt_stride_batch,
	o_out_base,
	o_out_stride_m,
	o_out_stride_n,
	o_out_stride_batch
);
	reg _sv2v_0;
	input wire clk;
	input wire rst_n;
	input wire i_psel;
	input wire i_penable;
	input wire i_pwrite;
	input wire [11:0] i_paddr;
	input wire [31:0] i_pwdata;
	output reg [31:0] o_prdata;
	output wire o_pready;
	input wire i_configure_pulse;
	input wire i_tile_busy;
	input wire i_status_done;
	input wire i_status_error;
	input wire i_status_buffer_idx;
	output wire o_ctrl_enable;
	output wire o_ctrl_tile_start;
	output wire o_ctrl_irq_en;
	output wire [1:0] o_mode_dataflow;
	output wire [11:0] o_tile_M;
	output wire [11:0] o_tile_N;
	output wire [11:0] o_tile_K;
	output wire [11:0] o_tile_batch;
	output wire [31:0] o_act_base;
	output wire [31:0] o_act_stride_m;
	output wire [31:0] o_act_stride_k;
	output wire [31:0] o_act_stride_batch;
	output wire [31:0] o_wgt_base;
	output wire [31:0] o_wgt_stride_k;
	output wire [31:0] o_wgt_stride_n;
	output wire [31:0] o_wgt_stride_batch;
	output wire [31:0] o_out_base;
	output wire [31:0] o_out_stride_m;
	output wire [31:0] o_out_stride_n;
	output wire [31:0] o_out_stride_batch;
	reg [1:0] apb_state_q;
	reg [1:0] apb_state_d;
	always @(*) begin
		if (_sv2v_0)
			;
		apb_state_d = apb_state_q;
		(* full_case, parallel_case *)
		case (apb_state_q)
			2'd0:
				if (i_psel)
					apb_state_d = (i_penable ? 2'd2 : 2'd1);
			2'd1:
				if (i_psel && i_penable)
					apb_state_d = 2'd2;
			2'd2: apb_state_d = 2'd0;
			default: apb_state_d = 2'd0;
		endcase
	end
	always @(posedge clk or negedge rst_n)
		if (!rst_n)
			apb_state_q <= 2'd0;
		else
			apb_state_q <= apb_state_d;
	assign o_pready = apb_state_q == 2'd2;
	localparam [11:0] L_REG_CTRL = 12'h000;
	localparam [11:0] L_REG_STATUS = 12'h004;
	localparam [11:0] L_REG_MODE = 12'h008;
	localparam [11:0] L_REG_TILE_M = 12'h010;
	localparam [11:0] L_REG_TILE_N = 12'h014;
	localparam [11:0] L_REG_TILE_K = 12'h018;
	localparam [11:0] L_REG_TILE_BATCH = 12'h01c;
	localparam [11:0] L_REG_ACT_BASE = 12'h020;
	localparam [11:0] L_REG_ACT_STR_M = 12'h024;
	localparam [11:0] L_REG_ACT_STR_K = 12'h028;
	localparam [11:0] L_REG_ACT_STR_B = 12'h02c;
	localparam [11:0] L_REG_WGT_BASE = 12'h030;
	localparam [11:0] L_REG_WGT_STR_K = 12'h034;
	localparam [11:0] L_REG_WGT_STR_N = 12'h038;
	localparam [11:0] L_REG_WGT_STR_B = 12'h03c;
	localparam [11:0] L_REG_OUT_BASE = 12'h040;
	localparam [11:0] L_REG_OUT_STR_M = 12'h044;
	localparam [11:0] L_REG_OUT_STR_N = 12'h048;
	localparam [11:0] L_REG_OUT_STR_B = 12'h04c;
	localparam [11:0] L_REG_IRQ_CLR = 12'h058;
	localparam [11:0] L_REG_IRQ_STATUS = 12'h05c;
	reg ctrl_enable_q;
	reg ctrl_irq_en_q;
	reg tile_start_pulse;
	reg [31:0] shadow_mode_q;
	reg [31:0] main_mode_q;
	reg [31:0] shadow_tile_m_q;
	reg [31:0] main_tile_m_q;
	reg [31:0] shadow_tile_n_q;
	reg [31:0] main_tile_n_q;
	reg [31:0] shadow_tile_k_q;
	reg [31:0] main_tile_k_q;
	reg [31:0] shadow_tile_b_q;
	reg [31:0] main_tile_b_q;
	reg [31:0] shadow_act_base_q;
	reg [31:0] main_act_base_q;
	reg [31:0] shadow_act_sm_q;
	reg [31:0] main_act_sm_q;
	reg [31:0] shadow_act_sk_q;
	reg [31:0] main_act_sk_q;
	reg [31:0] shadow_act_sb_q;
	reg [31:0] main_act_sb_q;
	reg [31:0] shadow_wgt_base_q;
	reg [31:0] main_wgt_base_q;
	reg [31:0] shadow_wgt_sk_q;
	reg [31:0] main_wgt_sk_q;
	reg [31:0] shadow_wgt_sn_q;
	reg [31:0] main_wgt_sn_q;
	reg [31:0] shadow_wgt_sb_q;
	reg [31:0] main_wgt_sb_q;
	reg [31:0] shadow_out_base_q;
	reg [31:0] main_out_base_q;
	reg [31:0] shadow_out_sm_q;
	reg [31:0] main_out_sm_q;
	reg [31:0] shadow_out_sn_q;
	reg [31:0] main_out_sn_q;
	reg [31:0] shadow_out_sb_q;
	reg [31:0] main_out_sb_q;
	reg irq_done_q;
	reg irq_error_q;
	wire wr_en;
	assign wr_en = (((apb_state_q == 2'd2) && i_pwrite) && i_psel) && i_penable;
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			ctrl_enable_q <= 1'b0;
			ctrl_irq_en_q <= 1'b0;
			tile_start_pulse <= 1'b0;
			shadow_mode_q <= 1'sb0;
			shadow_tile_m_q <= 1'sb0;
			shadow_tile_n_q <= 1'sb0;
			shadow_tile_k_q <= 1'sb0;
			shadow_tile_b_q <= 1'sb0;
			shadow_act_base_q <= 1'sb0;
			shadow_act_sm_q <= 1'sb0;
			shadow_act_sk_q <= 1'sb0;
			shadow_act_sb_q <= 1'sb0;
			shadow_wgt_base_q <= 1'sb0;
			shadow_wgt_sk_q <= 1'sb0;
			shadow_wgt_sn_q <= 1'sb0;
			shadow_wgt_sb_q <= 1'sb0;
			shadow_out_base_q <= 1'sb0;
			shadow_out_sm_q <= 1'sb0;
			shadow_out_sn_q <= 1'sb0;
			shadow_out_sb_q <= 1'sb0;
			irq_done_q <= 1'b0;
			irq_error_q <= 1'b0;
		end
		else begin
			if (i_psel)
				;
			tile_start_pulse <= 1'b0;
			if (wr_en)
				(* full_case, parallel_case *)
				case (i_paddr)
					L_REG_CTRL: begin
						ctrl_enable_q <= i_pwdata[0];
						tile_start_pulse <= i_pwdata[1];
						ctrl_irq_en_q <= i_pwdata[3];
					end
					L_REG_MODE: shadow_mode_q <= i_pwdata;
					L_REG_TILE_M: shadow_tile_m_q <= i_pwdata;
					L_REG_TILE_N: shadow_tile_n_q <= i_pwdata;
					L_REG_TILE_K: shadow_tile_k_q <= i_pwdata;
					L_REG_TILE_BATCH: shadow_tile_b_q <= i_pwdata;
					L_REG_ACT_BASE: shadow_act_base_q <= i_pwdata;
					L_REG_ACT_STR_M: shadow_act_sm_q <= i_pwdata;
					L_REG_ACT_STR_K: shadow_act_sk_q <= i_pwdata;
					L_REG_ACT_STR_B: shadow_act_sb_q <= i_pwdata;
					L_REG_WGT_BASE: shadow_wgt_base_q <= i_pwdata;
					L_REG_WGT_STR_K: shadow_wgt_sk_q <= i_pwdata;
					L_REG_WGT_STR_N: shadow_wgt_sn_q <= i_pwdata;
					L_REG_WGT_STR_B: shadow_wgt_sb_q <= i_pwdata;
					L_REG_OUT_BASE: shadow_out_base_q <= i_pwdata;
					L_REG_OUT_STR_M: shadow_out_sm_q <= i_pwdata;
					L_REG_OUT_STR_N: shadow_out_sn_q <= i_pwdata;
					L_REG_OUT_STR_B: shadow_out_sb_q <= i_pwdata;
					L_REG_IRQ_CLR: begin
						if (i_pwdata[0])
							irq_done_q <= 1'b0;
						if (i_pwdata[1])
							irq_error_q <= 1'b0;
					end
					default:
						;
				endcase
			if (i_status_done)
				irq_done_q <= 1'b1;
			if (i_status_error)
				irq_error_q <= 1'b1;
		end
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			main_mode_q <= 1'sb0;
			main_tile_m_q <= 1'sb0;
			main_tile_n_q <= 1'sb0;
			main_tile_k_q <= 1'sb0;
			main_tile_b_q <= 1'sb0;
			main_act_base_q <= 1'sb0;
			main_act_sm_q <= 1'sb0;
			main_act_sk_q <= 1'sb0;
			main_act_sb_q <= 1'sb0;
			main_wgt_base_q <= 1'sb0;
			main_wgt_sk_q <= 1'sb0;
			main_wgt_sn_q <= 1'sb0;
			main_wgt_sb_q <= 1'sb0;
			main_out_base_q <= 1'sb0;
			main_out_sm_q <= 1'sb0;
			main_out_sn_q <= 1'sb0;
			main_out_sb_q <= 1'sb0;
		end
		else if (i_configure_pulse) begin
			main_mode_q <= shadow_mode_q;
			main_tile_m_q <= shadow_tile_m_q;
			main_tile_n_q <= shadow_tile_n_q;
			main_tile_k_q <= shadow_tile_k_q;
			main_tile_b_q <= shadow_tile_b_q;
			main_act_base_q <= shadow_act_base_q;
			main_act_sm_q <= shadow_act_sm_q;
			main_act_sk_q <= shadow_act_sk_q;
			main_act_sb_q <= shadow_act_sb_q;
			main_wgt_base_q <= shadow_wgt_base_q;
			main_wgt_sk_q <= shadow_wgt_sk_q;
			main_wgt_sn_q <= shadow_wgt_sn_q;
			main_wgt_sb_q <= shadow_wgt_sb_q;
			main_out_base_q <= shadow_out_base_q;
			main_out_sm_q <= shadow_out_sm_q;
			main_out_sn_q <= shadow_out_sn_q;
			main_out_sb_q <= shadow_out_sb_q;
		end
	always @(*) begin
		if (_sv2v_0)
			;
		(* full_case, parallel_case *)
		case (i_paddr)
			L_REG_CTRL: o_prdata = {28'd0, ctrl_irq_en_q, 2'b00, ctrl_enable_q};
			L_REG_STATUS: o_prdata = {28'd0, i_status_buffer_idx, i_status_error, i_status_done, i_tile_busy};
			L_REG_MODE: o_prdata = shadow_mode_q;
			L_REG_TILE_M: o_prdata = shadow_tile_m_q;
			L_REG_TILE_N: o_prdata = shadow_tile_n_q;
			L_REG_TILE_K: o_prdata = shadow_tile_k_q;
			L_REG_TILE_BATCH: o_prdata = shadow_tile_b_q;
			L_REG_ACT_BASE: o_prdata = shadow_act_base_q;
			L_REG_ACT_STR_M: o_prdata = shadow_act_sm_q;
			L_REG_ACT_STR_K: o_prdata = shadow_act_sk_q;
			L_REG_ACT_STR_B: o_prdata = shadow_act_sb_q;
			L_REG_WGT_BASE: o_prdata = shadow_wgt_base_q;
			L_REG_WGT_STR_K: o_prdata = shadow_wgt_sk_q;
			L_REG_WGT_STR_N: o_prdata = shadow_wgt_sn_q;
			L_REG_WGT_STR_B: o_prdata = shadow_wgt_sb_q;
			L_REG_OUT_BASE: o_prdata = shadow_out_base_q;
			L_REG_OUT_STR_M: o_prdata = shadow_out_sm_q;
			L_REG_OUT_STR_N: o_prdata = shadow_out_sn_q;
			L_REG_OUT_STR_B: o_prdata = shadow_out_sb_q;
			L_REG_IRQ_STATUS: o_prdata = {30'd0, irq_error_q, irq_done_q};
			default: o_prdata = 32'd0;
		endcase
	end
	assign o_ctrl_enable = ctrl_enable_q;
	assign o_ctrl_tile_start = tile_start_pulse;
	assign o_ctrl_irq_en = ctrl_irq_en_q;
	assign o_mode_dataflow = main_mode_q[1:0];
	assign o_tile_M = main_tile_m_q[11:0];
	assign o_tile_N = main_tile_n_q[11:0];
	assign o_tile_K = main_tile_k_q[11:0];
	assign o_tile_batch = main_tile_b_q[11:0];
	assign o_act_base = main_act_base_q;
	assign o_act_stride_m = main_act_sm_q;
	assign o_act_stride_k = main_act_sk_q;
	assign o_act_stride_batch = main_act_sb_q;
	assign o_wgt_base = main_wgt_base_q;
	assign o_wgt_stride_k = main_wgt_sk_q;
	assign o_wgt_stride_n = main_wgt_sn_q;
	assign o_wgt_stride_batch = main_wgt_sb_q;
	assign o_out_base = main_out_base_q;
	assign o_out_stride_m = main_out_sm_q;
	assign o_out_stride_n = main_out_sn_q;
	assign o_out_stride_batch = main_out_sb_q;
	initial _sv2v_0 = 0;
endmodule
module buffer_toggle (
	clk,
	rst_n,
	i_compute_toggle,
	i_fill_done,
	o_compute_buf_idx,
	o_fill_buf_idx
);
	input wire clk;
	input wire rst_n;
	input wire i_compute_toggle;
	input wire i_fill_done;
	output wire o_compute_buf_idx;
	output wire o_fill_buf_idx;
	reg compute_buf_idx_q;
	reg fill_buf_idx_q;
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			compute_buf_idx_q <= 1'b0;
			fill_buf_idx_q <= 1'b1;
		end
		else begin
			if (i_compute_toggle)
				compute_buf_idx_q <= ~compute_buf_idx_q;
			if (i_fill_done)
				fill_buf_idx_q <= ~fill_buf_idx_q;
		end
	assign o_compute_buf_idx = compute_buf_idx_q;
	assign o_fill_buf_idx = fill_buf_idx_q;
endmodule
module bank_rd_mux_act (
	clk,
	rst_n,
	i_rdata,
	i_rvalid,
	o_data,
	o_valid
);
	parameter signed [31:0] N = 16;
	parameter signed [31:0] DATA_W = 8;
	input wire clk;
	input wire rst_n;
	input wire [(N * DATA_W) - 1:0] i_rdata;
	input wire [N - 1:0] i_rvalid;
	output wire [(N * DATA_W) - 1:0] o_data;
	output wire [N - 1:0] o_valid;
	assign o_data = i_rdata;
	assign o_valid = i_rvalid;
endmodule
module bank_rd_mux_wgt (
	clk,
	rst_n,
	i_rdata,
	i_rvalid,
	o_data,
	o_valid
);
	parameter signed [31:0] N = 16;
	parameter signed [31:0] DATA_W = 8;
	input wire clk;
	input wire rst_n;
	input wire [(N * DATA_W) - 1:0] i_rdata;
	input wire [N - 1:0] i_rvalid;
	output wire [(N * DATA_W) - 1:0] o_data;
	output wire [N - 1:0] o_valid;
	assign o_data = i_rdata;
	assign o_valid = i_rvalid;
endmodule
module agu (
	clk,
	rst_n,
	i_tile_start,
	i_mode_select,
	i_tile_bound_M,
	i_tile_bound_N,
	i_tile_bound_K,
	i_tile_bound_batch,
	i_act_base,
	i_wgt_base,
	i_out_base,
	i_act_stride_M,
	i_act_stride_K,
	i_act_stride_batch,
	i_wgt_stride_K,
	i_wgt_stride_N,
	i_wgt_stride_batch,
	i_out_stride_M,
	i_out_stride_N,
	i_out_stride_batch,
	i_skew_act_full,
	i_skew_wgt_full,
	i_fifo_act_push_ready,
	i_fifo_wgt_push_ready,
	i_drain_active,
	o_act_addr,
	o_wgt_addr,
	o_out_addr,
	o_act_addr_valid,
	o_wgt_addr_valid,
	o_out_addr_valid,
	o_last_addr_pulse,
	o_agu_busy
);
	reg _sv2v_0;
	parameter signed [31:0] N = 16;
	parameter signed [31:0] ADDR_W = 16;
	parameter signed [31:0] STRIDE_W = 32;
	parameter signed [31:0] BOUND_W = 12;
	parameter signed [31:0] MODE_W = 2;
	input wire clk;
	input wire rst_n;
	input wire i_tile_start;
	input wire [MODE_W - 1:0] i_mode_select;
	input wire [BOUND_W - 1:0] i_tile_bound_M;
	input wire [BOUND_W - 1:0] i_tile_bound_N;
	input wire [BOUND_W - 1:0] i_tile_bound_K;
	input wire [BOUND_W - 1:0] i_tile_bound_batch;
	input wire [STRIDE_W - 1:0] i_act_base;
	input wire [STRIDE_W - 1:0] i_wgt_base;
	input wire [STRIDE_W - 1:0] i_out_base;
	input wire [STRIDE_W - 1:0] i_act_stride_M;
	input wire [STRIDE_W - 1:0] i_act_stride_K;
	input wire [STRIDE_W - 1:0] i_act_stride_batch;
	input wire [STRIDE_W - 1:0] i_wgt_stride_K;
	input wire [STRIDE_W - 1:0] i_wgt_stride_N;
	input wire [STRIDE_W - 1:0] i_wgt_stride_batch;
	input wire [STRIDE_W - 1:0] i_out_stride_M;
	input wire [STRIDE_W - 1:0] i_out_stride_N;
	input wire [STRIDE_W - 1:0] i_out_stride_batch;
	input wire [N - 1:0] i_skew_act_full;
	input wire [N - 1:0] i_skew_wgt_full;
	input wire [N - 1:0] i_fifo_act_push_ready;
	input wire [N - 1:0] i_fifo_wgt_push_ready;
	input wire i_drain_active;
	output wire [(N * ADDR_W) - 1:0] o_act_addr;
	output wire [(N * ADDR_W) - 1:0] o_wgt_addr;
	output wire [(N * ADDR_W) - 1:0] o_out_addr;
	output wire [N - 1:0] o_act_addr_valid;
	output wire [N - 1:0] o_wgt_addr_valid;
	output wire [N - 1:0] o_out_addr_valid;
	output wire o_last_addr_pulse;
	output wire o_agu_busy;
	reg agu_active_q;
	reg [N - 1:0] act_lane_mask;
	reg [N - 1:0] wgt_lane_mask;
	function automatic [BOUND_W - 1:0] sv2v_cast_46E18;
		input reg [BOUND_W - 1:0] inp;
		sv2v_cast_46E18 = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_1
			reg signed [31:0] i;
			for (i = 0; i < N; i = i + 1)
				begin
					act_lane_mask[i] = sv2v_cast_46E18($unsigned(i)) < i_tile_bound_M;
					wgt_lane_mask[i] = sv2v_cast_46E18($unsigned(i)) < i_tile_bound_N;
				end
		end
	end
	wire stall;
	assign stall = |((i_skew_act_full | ~i_fifo_act_push_ready) & act_lane_mask) | (|((i_skew_wgt_full | ~i_fifo_wgt_push_ready) & wgt_lane_mask));
	reg [BOUND_W - 1:0] l_M_q;
	reg [BOUND_W - 1:0] l_N_q;
	reg [BOUND_W - 1:0] l_K_q;
	reg [BOUND_W - 1:0] l_batch_q;
	reg [BOUND_W - 1:0] l_M_d;
	reg [BOUND_W - 1:0] l_N_d;
	reg [BOUND_W - 1:0] l_K_d;
	reg [BOUND_W - 1:0] l_batch_d;
	reg last_addr_pulse_q;
	reg [MODE_W - 1:0] mode_q;
	wire at_last_N;
	wire at_last_M;
	wire at_last_K;
	wire at_last_B;
	assign at_last_N = l_N_q == (i_tile_bound_N - 1'b1);
	assign at_last_M = l_M_q == (i_tile_bound_M - 1'b1);
	assign at_last_K = l_K_q == (i_tile_bound_K - 1'b1);
	assign at_last_B = l_batch_q == (i_tile_bound_batch - 1'b1);
	reg last_now;
	always @(*) begin
		if (_sv2v_0)
			;
		l_M_d = l_M_q;
		l_N_d = l_N_q;
		l_K_d = l_K_q;
		l_batch_d = l_batch_q;
		last_now = 1'b0;
		if (agu_active_q && !stall)
			(* full_case, parallel_case *)
			case (mode_q)
				2'b00:
					if (at_last_N) begin
						l_N_d = 1'sb0;
						if (at_last_M) begin
							l_M_d = 1'sb0;
							if (at_last_K) begin
								l_K_d = 1'sb0;
								if (at_last_B) begin
									l_batch_d = 1'sb0;
									last_now = 1'b1;
								end
								else
									l_batch_d = l_batch_q + 1'b1;
							end
							else
								l_K_d = l_K_q + 1'b1;
						end
						else
							l_M_d = l_M_q + 1'b1;
					end
					else
						l_N_d = l_N_q + 1'b1;
				2'b01:
					if (at_last_K) begin
						l_K_d = 1'sb0;
						if (at_last_N) begin
							l_N_d = 1'sb0;
							if (at_last_M) begin
								l_M_d = 1'sb0;
								if (at_last_B) begin
									l_batch_d = 1'sb0;
									last_now = 1'b1;
								end
								else
									l_batch_d = l_batch_q + 1'b1;
							end
							else
								l_M_d = l_M_q + 1'b1;
						end
						else
							l_N_d = l_N_q + 1'b1;
					end
					else
						l_K_d = l_K_q + 1'b1;
				default:
					;
			endcase
	end
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			agu_active_q <= 1'b0;
			l_M_q <= 1'sb0;
			l_N_q <= 1'sb0;
			l_K_q <= 1'sb0;
			l_batch_q <= 1'sb0;
			last_addr_pulse_q <= 1'b0;
			mode_q <= 1'sb0;
		end
		else begin
			last_addr_pulse_q <= 1'b0;
			if (i_tile_start) begin
				agu_active_q <= 1'b1;
				mode_q <= i_mode_select;
				l_M_q <= 1'sb0;
				l_N_q <= 1'sb0;
				l_K_q <= 1'sb0;
				l_batch_q <= 1'sb0;
			end
			else if ((agu_active_q && last_now) && !stall) begin
				agu_active_q <= 1'b0;
				last_addr_pulse_q <= 1'b1;
			end
			else begin
				l_M_q <= l_M_d;
				l_N_q <= l_N_d;
				l_K_q <= l_K_d;
				l_batch_q <= l_batch_d;
			end
		end
	assign o_agu_busy = agu_active_q;
	assign o_last_addr_pulse = last_addr_pulse_q;
	reg [STRIDE_W - 1:0] act_p_M;
	reg [STRIDE_W - 1:0] act_p_K;
	reg [STRIDE_W - 1:0] act_p_batch;
	reg [STRIDE_W - 1:0] wgt_p_K;
	reg [STRIDE_W - 1:0] wgt_p_N;
	reg [STRIDE_W - 1:0] wgt_p_batch;
	reg [STRIDE_W - 1:0] out_p_M;
	reg [STRIDE_W - 1:0] out_p_N;
	reg [STRIDE_W - 1:0] out_p_batch;
	function automatic [STRIDE_W - 1:0] sv2v_cast_BD558;
		input reg [STRIDE_W - 1:0] inp;
		sv2v_cast_BD558 = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		act_p_M = sv2v_cast_BD558(l_M_q * i_act_stride_M);
		act_p_K = sv2v_cast_BD558(l_K_q * i_act_stride_K);
		act_p_batch = sv2v_cast_BD558(l_batch_q * i_act_stride_batch);
		wgt_p_K = sv2v_cast_BD558(l_K_q * i_wgt_stride_K);
		wgt_p_N = sv2v_cast_BD558(l_N_q * i_wgt_stride_N);
		wgt_p_batch = sv2v_cast_BD558(l_batch_q * i_wgt_stride_batch);
		out_p_M = sv2v_cast_BD558(l_M_q * i_out_stride_M);
		out_p_N = sv2v_cast_BD558(l_N_q * i_out_stride_N);
		out_p_batch = sv2v_cast_BD558(l_batch_q * i_out_stride_batch);
	end
	reg s1_active_q;
	reg [STRIDE_W - 1:0] s1_act_base_q;
	reg [STRIDE_W - 1:0] s1_wgt_base_q;
	reg [STRIDE_W - 1:0] s1_out_base_q;
	reg s1_wgt_gate_q;
	reg s1_out_gate_q;
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			s1_active_q <= 1'b0;
			s1_act_base_q <= 1'sb0;
			s1_wgt_base_q <= 1'sb0;
			s1_out_base_q <= 1'sb0;
			s1_wgt_gate_q <= 1'b0;
			s1_out_gate_q <= 1'b0;
		end
		else if (!stall) begin
			s1_active_q <= agu_active_q;
			s1_act_base_q <= ((i_act_base + act_p_M) + act_p_K) + act_p_batch;
			s1_wgt_base_q <= ((i_wgt_base + wgt_p_K) + wgt_p_N) + wgt_p_batch;
			s1_out_base_q <= ((i_out_base + out_p_M) + out_p_N) + out_p_batch;
			s1_wgt_gate_q <= (mode_q == 2'b00 ? (l_M_q == {BOUND_W {1'sb0}}) && (l_N_q == {BOUND_W {1'sb0}}) : 1'b1);
			s1_out_gate_q <= i_drain_active;
		end
	reg [(N * ADDR_W) - 1:0] act_addr_q;
	reg [(N * ADDR_W) - 1:0] wgt_addr_q;
	reg [(N * ADDR_W) - 1:0] out_addr_q;
	reg [N - 1:0] act_valid_q;
	reg [N - 1:0] wgt_valid_q;
	reg [N - 1:0] out_valid_q;
	function automatic signed [STRIDE_W - 1:0] sv2v_cast_BD558_signed;
		input reg signed [STRIDE_W - 1:0] inp;
		sv2v_cast_BD558_signed = inp;
	endfunction
	function automatic [ADDR_W - 1:0] sv2v_cast_8FFD8;
		input reg [ADDR_W - 1:0] inp;
		sv2v_cast_8FFD8 = inp;
	endfunction
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			act_addr_q <= 1'sb0;
			wgt_addr_q <= 1'sb0;
			out_addr_q <= 1'sb0;
			act_valid_q <= 1'sb0;
			wgt_valid_q <= 1'sb0;
			out_valid_q <= 1'sb0;
		end
		else if (!stall) begin : sv2v_autoblock_2
			reg signed [31:0] k;
			for (k = 0; k < N; k = k + 1)
				begin
					act_addr_q[k * ADDR_W+:ADDR_W] <= sv2v_cast_8FFD8(s1_act_base_q + (sv2v_cast_BD558_signed(k) * i_act_stride_M));
					wgt_addr_q[k * ADDR_W+:ADDR_W] <= sv2v_cast_8FFD8(s1_wgt_base_q + (sv2v_cast_BD558_signed(k) * i_wgt_stride_N));
					out_addr_q[k * ADDR_W+:ADDR_W] <= sv2v_cast_8FFD8(s1_out_base_q + (sv2v_cast_BD558_signed(k) * i_out_stride_N));
					act_valid_q[k] <= s1_active_q & act_lane_mask[k];
					wgt_valid_q[k] <= (s1_active_q & s1_wgt_gate_q) & wgt_lane_mask[k];
					out_valid_q[k] <= (s1_active_q & s1_out_gate_q) & wgt_lane_mask[k];
				end
		end
	assign o_act_addr = act_addr_q;
	assign o_wgt_addr = wgt_addr_q;
	assign o_out_addr = out_addr_q;
	assign o_act_addr_valid = act_valid_q & {N {!stall}};
	assign o_wgt_addr_valid = wgt_valid_q & {N {!stall}};
	assign o_out_addr_valid = out_valid_q & {N {!stall}};
	initial _sv2v_0 = 0;
endmodule
module sram_act_bank_group (
	clk,
	rst_n,
	i_compute_ce,
	i_compute_addr,
	o_compute_rdata,
	i_fill_ce,
	i_fill_we,
	i_fill_addr,
	i_fill_wdata,
	i_compute_buf_idx,
	i_fill_buf_idx
);
	reg _sv2v_0;
	parameter signed [31:0] N = 16;
	parameter signed [31:0] DATA_W = 8;
	parameter signed [31:0] ADDR_W = 16;
	parameter signed [31:0] DEPTH = 65536;
	input wire clk;
	input wire rst_n;
	input wire [N - 1:0] i_compute_ce;
	input wire [(N * ADDR_W) - 1:0] i_compute_addr;
	output reg [(N * DATA_W) - 1:0] o_compute_rdata;
	input wire [N - 1:0] i_fill_ce;
	input wire [N - 1:0] i_fill_we;
	input wire [(N * ADDR_W) - 1:0] i_fill_addr;
	input wire [(N * DATA_W) - 1:0] i_fill_wdata;
	input wire i_compute_buf_idx;
	input wire i_fill_buf_idx;
	wire unused_rst_n;
	assign unused_rst_n = rst_n;
	wire [(N * DATA_W) - 1:0] bufA_rdata;
	wire [(N * DATA_W) - 1:0] bufB_rdata;
	reg [N - 1:0] bufA_ce;
	reg [N - 1:0] bufA_we;
	reg [(N * ADDR_W) - 1:0] bufA_addr;
	reg [(N * DATA_W) - 1:0] bufA_wdata;
	reg [N - 1:0] bufB_ce;
	reg [N - 1:0] bufB_we;
	reg [(N * ADDR_W) - 1:0] bufB_addr;
	reg [(N * DATA_W) - 1:0] bufB_wdata;
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_1
			reg signed [31:0] k;
			for (k = 0; k < N; k = k + 1)
				if (i_compute_buf_idx == 1'b0) begin
					bufA_ce[k] = i_compute_ce[k];
					bufA_we[k] = 1'b0;
					bufA_addr[k * ADDR_W+:ADDR_W] = i_compute_addr[k * ADDR_W+:ADDR_W];
					bufA_wdata[k * DATA_W+:DATA_W] = 1'sb0;
					bufB_ce[k] = i_fill_ce[k];
					bufB_we[k] = i_fill_we[k];
					bufB_addr[k * ADDR_W+:ADDR_W] = i_fill_addr[k * ADDR_W+:ADDR_W];
					bufB_wdata[k * DATA_W+:DATA_W] = i_fill_wdata[k * DATA_W+:DATA_W];
				end
				else begin
					bufB_ce[k] = i_compute_ce[k];
					bufB_we[k] = 1'b0;
					bufB_addr[k * ADDR_W+:ADDR_W] = i_compute_addr[k * ADDR_W+:ADDR_W];
					bufB_wdata[k * DATA_W+:DATA_W] = 1'sb0;
					bufA_ce[k] = i_fill_ce[k];
					bufA_we[k] = i_fill_we[k];
					bufA_addr[k * ADDR_W+:ADDR_W] = i_fill_addr[k * ADDR_W+:ADDR_W];
					bufA_wdata[k * DATA_W+:DATA_W] = i_fill_wdata[k * DATA_W+:DATA_W];
				end
		end
	end
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_2
			reg signed [31:0] k;
			for (k = 0; k < N; k = k + 1)
				o_compute_rdata[k * DATA_W+:DATA_W] = (i_compute_buf_idx == 1'b0 ? bufA_rdata[k * DATA_W+:DATA_W] : bufB_rdata[k * DATA_W+:DATA_W]);
		end
	end
	wire unused_fill_idx;
	assign unused_fill_idx = i_fill_buf_idx;
	genvar _gv_gk_1;
	generate
		for (_gv_gk_1 = 0; _gv_gk_1 < N; _gv_gk_1 = _gv_gk_1 + 1) begin : gen_bank
			localparam gk = _gv_gk_1;
			sram_sp #(
				.DEPTH(DEPTH),
				.WIDTH(DATA_W)
			) u_mem_bufA(
				.clk(clk),
				.i_ce(bufA_ce[gk]),
				.i_we(bufA_we[gk]),
				.i_addr(bufA_addr[gk * ADDR_W+:ADDR_W]),
				.i_wdata(bufA_wdata[gk * DATA_W+:DATA_W]),
				.o_rdata(bufA_rdata[gk * DATA_W+:DATA_W])
			);
			sram_sp #(
				.DEPTH(DEPTH),
				.WIDTH(DATA_W)
			) u_mem_bufB(
				.clk(clk),
				.i_ce(bufB_ce[gk]),
				.i_we(bufB_we[gk]),
				.i_addr(bufB_addr[gk * ADDR_W+:ADDR_W]),
				.i_wdata(bufB_wdata[gk * DATA_W+:DATA_W]),
				.o_rdata(bufB_rdata[gk * DATA_W+:DATA_W])
			);
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module sram_wgt_bank_group (
	clk,
	rst_n,
	i_compute_ce,
	i_compute_addr,
	o_compute_rdata,
	i_fill_ce,
	i_fill_we,
	i_fill_addr,
	i_fill_wdata,
	i_compute_buf_idx,
	i_fill_buf_idx
);
	reg _sv2v_0;
	parameter signed [31:0] N = 16;
	parameter signed [31:0] DATA_W = 8;
	parameter signed [31:0] ADDR_W = 16;
	parameter signed [31:0] DEPTH = 65536;
	input wire clk;
	input wire rst_n;
	input wire [N - 1:0] i_compute_ce;
	input wire [(N * ADDR_W) - 1:0] i_compute_addr;
	output reg [(N * DATA_W) - 1:0] o_compute_rdata;
	input wire [N - 1:0] i_fill_ce;
	input wire [N - 1:0] i_fill_we;
	input wire [(N * ADDR_W) - 1:0] i_fill_addr;
	input wire [(N * DATA_W) - 1:0] i_fill_wdata;
	input wire i_compute_buf_idx;
	input wire i_fill_buf_idx;
	wire unused_rst_n;
	assign unused_rst_n = rst_n;
	wire [(N * DATA_W) - 1:0] bufA_rdata;
	wire [(N * DATA_W) - 1:0] bufB_rdata;
	reg [N - 1:0] bufA_ce;
	reg [N - 1:0] bufA_we;
	reg [(N * ADDR_W) - 1:0] bufA_addr;
	reg [(N * DATA_W) - 1:0] bufA_wdata;
	reg [N - 1:0] bufB_ce;
	reg [N - 1:0] bufB_we;
	reg [(N * ADDR_W) - 1:0] bufB_addr;
	reg [(N * DATA_W) - 1:0] bufB_wdata;
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_1
			reg signed [31:0] k;
			for (k = 0; k < N; k = k + 1)
				if (i_compute_buf_idx == 1'b0) begin
					bufA_ce[k] = i_compute_ce[k];
					bufA_we[k] = 1'b0;
					bufA_addr[k * ADDR_W+:ADDR_W] = i_compute_addr[k * ADDR_W+:ADDR_W];
					bufA_wdata[k * DATA_W+:DATA_W] = 1'sb0;
					bufB_ce[k] = i_fill_ce[k];
					bufB_we[k] = i_fill_we[k];
					bufB_addr[k * ADDR_W+:ADDR_W] = i_fill_addr[k * ADDR_W+:ADDR_W];
					bufB_wdata[k * DATA_W+:DATA_W] = i_fill_wdata[k * DATA_W+:DATA_W];
				end
				else begin
					bufB_ce[k] = i_compute_ce[k];
					bufB_we[k] = 1'b0;
					bufB_addr[k * ADDR_W+:ADDR_W] = i_compute_addr[k * ADDR_W+:ADDR_W];
					bufB_wdata[k * DATA_W+:DATA_W] = 1'sb0;
					bufA_ce[k] = i_fill_ce[k];
					bufA_we[k] = i_fill_we[k];
					bufA_addr[k * ADDR_W+:ADDR_W] = i_fill_addr[k * ADDR_W+:ADDR_W];
					bufA_wdata[k * DATA_W+:DATA_W] = i_fill_wdata[k * DATA_W+:DATA_W];
				end
		end
	end
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_2
			reg signed [31:0] k;
			for (k = 0; k < N; k = k + 1)
				o_compute_rdata[k * DATA_W+:DATA_W] = (i_compute_buf_idx == 1'b0 ? bufA_rdata[k * DATA_W+:DATA_W] : bufB_rdata[k * DATA_W+:DATA_W]);
		end
	end
	wire unused_fill_idx;
	assign unused_fill_idx = i_fill_buf_idx;
	genvar _gv_gk_2;
	generate
		for (_gv_gk_2 = 0; _gv_gk_2 < N; _gv_gk_2 = _gv_gk_2 + 1) begin : gen_bank
			localparam gk = _gv_gk_2;
			sram_sp #(
				.DEPTH(DEPTH),
				.WIDTH(DATA_W)
			) u_mem_bufA(
				.clk(clk),
				.i_ce(bufA_ce[gk]),
				.i_we(bufA_we[gk]),
				.i_addr(bufA_addr[gk * ADDR_W+:ADDR_W]),
				.i_wdata(bufA_wdata[gk * DATA_W+:DATA_W]),
				.o_rdata(bufA_rdata[gk * DATA_W+:DATA_W])
			);
			sram_sp #(
				.DEPTH(DEPTH),
				.WIDTH(DATA_W)
			) u_mem_bufB(
				.clk(clk),
				.i_ce(bufB_ce[gk]),
				.i_we(bufB_we[gk]),
				.i_addr(bufB_addr[gk * ADDR_W+:ADDR_W]),
				.i_wdata(bufB_wdata[gk * DATA_W+:DATA_W]),
				.o_rdata(bufB_rdata[gk * DATA_W+:DATA_W])
			);
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module sram_out_bank_group (
	clk,
	rst_n,
	i_sa_valid,
	i_sa_data,
	i_sa_waddr,
	o_sa_ready,
	i_fill_ce,
	i_fill_addr,
	o_fill_rdata,
	i_compute_buf_idx,
	i_fill_buf_idx
);
	reg _sv2v_0;
	parameter signed [31:0] N = 16;
	parameter signed [31:0] ACC_W = 32;
	parameter signed [31:0] ADDR_W = 16;
	parameter signed [31:0] DEPTH = 65536;
	input wire clk;
	input wire rst_n;
	input wire [N - 1:0] i_sa_valid;
	input wire [(N * ACC_W) - 1:0] i_sa_data;
	input wire [(N * ADDR_W) - 1:0] i_sa_waddr;
	output reg [N - 1:0] o_sa_ready;
	input wire [N - 1:0] i_fill_ce;
	input wire [(N * ADDR_W) - 1:0] i_fill_addr;
	output reg [(N * ACC_W) - 1:0] o_fill_rdata;
	input wire i_compute_buf_idx;
	input wire i_fill_buf_idx;
	wire unused_rst_n;
	assign unused_rst_n = rst_n;
	wire unused_fill_idx;
	assign unused_fill_idx = i_fill_buf_idx;
	wire [(N * ACC_W) - 1:0] bufA_rdata;
	wire [(N * ACC_W) - 1:0] bufB_rdata;
	reg [N - 1:0] bufA_ce;
	reg [N - 1:0] bufA_we;
	reg [(N * ADDR_W) - 1:0] bufA_addr;
	reg [(N * ACC_W) - 1:0] bufA_wdata;
	reg [N - 1:0] bufB_ce;
	reg [N - 1:0] bufB_we;
	reg [(N * ADDR_W) - 1:0] bufB_addr;
	reg [(N * ACC_W) - 1:0] bufB_wdata;
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_1
			reg signed [31:0] k;
			for (k = 0; k < N; k = k + 1)
				begin
					if (i_compute_buf_idx == 1'b0) begin
						bufA_ce[k] = i_sa_valid[k];
						bufA_we[k] = i_sa_valid[k];
						bufA_addr[k * ADDR_W+:ADDR_W] = i_sa_waddr[k * ADDR_W+:ADDR_W];
						bufA_wdata[k * ACC_W+:ACC_W] = i_sa_data[k * ACC_W+:ACC_W];
						bufB_ce[k] = i_fill_ce[k];
						bufB_we[k] = 1'b0;
						bufB_addr[k * ADDR_W+:ADDR_W] = i_fill_addr[k * ADDR_W+:ADDR_W];
						bufB_wdata[k * ACC_W+:ACC_W] = 1'sb0;
					end
					else begin
						bufB_ce[k] = i_sa_valid[k];
						bufB_we[k] = i_sa_valid[k];
						bufB_addr[k * ADDR_W+:ADDR_W] = i_sa_waddr[k * ADDR_W+:ADDR_W];
						bufB_wdata[k * ACC_W+:ACC_W] = i_sa_data[k * ACC_W+:ACC_W];
						bufA_ce[k] = i_fill_ce[k];
						bufA_we[k] = 1'b0;
						bufA_addr[k * ADDR_W+:ADDR_W] = i_fill_addr[k * ADDR_W+:ADDR_W];
						bufA_wdata[k * ACC_W+:ACC_W] = 1'sb0;
					end
					o_fill_rdata[k * ACC_W+:ACC_W] = (i_compute_buf_idx == 1'b0 ? bufB_rdata[k * ACC_W+:ACC_W] : bufA_rdata[k * ACC_W+:ACC_W]);
					o_sa_ready[k] = 1'b1;
				end
		end
	end
	genvar _gv_gk_3;
	generate
		for (_gv_gk_3 = 0; _gv_gk_3 < N; _gv_gk_3 = _gv_gk_3 + 1) begin : gen_bank
			localparam gk = _gv_gk_3;
			sram_sp #(
				.DEPTH(DEPTH),
				.WIDTH(ACC_W)
			) u_mem_bufA(
				.clk(clk),
				.i_ce(bufA_ce[gk]),
				.i_we(bufA_we[gk]),
				.i_addr(bufA_addr[gk * ADDR_W+:ADDR_W]),
				.i_wdata(bufA_wdata[gk * ACC_W+:ACC_W]),
				.o_rdata(bufA_rdata[gk * ACC_W+:ACC_W])
			);
			sram_sp #(
				.DEPTH(DEPTH),
				.WIDTH(ACC_W)
			) u_mem_bufB(
				.clk(clk),
				.i_ce(bufB_ce[gk]),
				.i_we(bufB_we[gk]),
				.i_addr(bufB_addr[gk * ADDR_W+:ADDR_W]),
				.i_wdata(bufB_wdata[gk * ACC_W+:ACC_W]),
				.o_rdata(bufB_rdata[gk * ACC_W+:ACC_W])
			);
		end
	endgenerate
	initial _sv2v_0 = 0;
endmodule
module skew_fifo_act (
	clk,
	rst_n,
	i_push_valid,
	i_push_data,
	i_pop_ready,
	i_drain_req,
	o_push_ready,
	o_pop_valid,
	o_pop_data,
	o_skew_empty,
	o_skew_full
);
	reg _sv2v_0;
	parameter signed [31:0] N = 16;
	parameter signed [31:0] DATA_W = 8;
	input wire clk;
	input wire rst_n;
	input wire [N - 1:0] i_push_valid;
	input wire [(N * DATA_W) - 1:0] i_push_data;
	input wire [N - 1:0] i_pop_ready;
	input wire i_drain_req;
	output wire [N - 1:0] o_push_ready;
	output wire [N - 1:0] o_pop_valid;
	output wire [(N * DATA_W) - 1:0] o_pop_data;
	output wire o_skew_empty;
	output wire [N - 1:0] o_skew_full;
	reg [((N * N) * DATA_W) - 1:0] chain_data_q;
	reg [(N * N) - 1:0] chain_vld_q;
	reg [(N * $clog2(N + 1)) - 1:0] occupancy_q;
	reg [N - 1:0] skid_vld_q;
	reg [(N * DATA_W) - 1:0] skid_data_q;
	reg [N - 1:0] pop_en;
	wire [N - 1:0] row_empty;
	wire [N - 1:0] chain_full_c;
	wire [N - 1:0] chain_accept_c;
	wire [N - 1:0] s0_vld_c;
	wire [(N * DATA_W) - 1:0] s0_data_c;
	wire [N - 1:0] chain_push_c;
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_1
			reg signed [31:0] i;
			for (i = 0; i < N; i = i + 1)
				pop_en[i] = i_pop_ready[i] & o_pop_valid[i];
		end
	end
	assign chain_full_c[0] = 1'b0;
	assign chain_accept_c[0] = 1'b1;
	assign s0_vld_c[0] = 1'b0;
	assign s0_data_c[0+:DATA_W] = 1'sb0;
	assign chain_push_c[0] = 1'b0;
	assign o_push_ready[0] = 1'b1;
	assign o_pop_valid[0] = i_push_valid[0];
	assign o_pop_data[0+:DATA_W] = i_push_data[0+:DATA_W];
	assign o_skew_full[0] = 1'b0;
	assign row_empty[0] = 1'b1;
	genvar _gv_gi_1;
	function automatic signed [$clog2(N + 1) - 1:0] sv2v_cast_54CAC_signed;
		input reg signed [$clog2(N + 1) - 1:0] inp;
		sv2v_cast_54CAC_signed = inp;
	endfunction
	generate
		for (_gv_gi_1 = 1; _gv_gi_1 < N; _gv_gi_1 = _gv_gi_1 + 1) begin : gen_row
			localparam gi = _gv_gi_1;
			localparam signed [31:0] L_DEPTH = gi;
			localparam [$clog2(N + 1) - 1:0] L_D = sv2v_cast_54CAC_signed(gi);
			assign chain_full_c[gi] = occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] == L_D;
			assign chain_accept_c[gi] = ~chain_vld_q[(gi * N) + (L_DEPTH - 1)] | pop_en[gi];
			assign s0_vld_c[gi] = skid_vld_q[gi] | i_push_valid[gi];
			assign s0_data_c[gi * DATA_W+:DATA_W] = (skid_vld_q[gi] ? skid_data_q[gi * DATA_W+:DATA_W] : i_push_data[gi * DATA_W+:DATA_W]);
			assign chain_push_c[gi] = s0_vld_c[gi] & chain_accept_c[gi];
			assign o_push_ready[gi] = ~skid_vld_q[gi] & ~i_drain_req;
			assign o_skew_full[gi] = chain_full_c[gi];
			wire drain_flush_c;
			if (L_DEPTH > 1) begin : gen_drain_flush
				assign drain_flush_c = (i_drain_req & ~chain_vld_q[(gi * N) + (L_DEPTH - 1)]) & |chain_vld_q[(gi * N) + ((L_DEPTH - 2) >= 0 ? L_DEPTH - 2 : ((L_DEPTH - 2) + ((L_DEPTH - 2) >= 0 ? L_DEPTH - 1 : 3 - L_DEPTH)) - 1)-:((L_DEPTH - 2) >= 0 ? L_DEPTH - 1 : 3 - L_DEPTH)];
			end
			else begin : gen_drain_flush
				assign drain_flush_c = 1'b0;
			end
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					skid_vld_q[gi] <= 1'b0;
					skid_data_q[gi * DATA_W+:DATA_W] <= 1'sb0;
				end
				else if (!skid_vld_q[gi]) begin
					if (i_push_valid[gi] & ~chain_accept_c[gi]) begin
						skid_vld_q[gi] <= 1'b1;
						skid_data_q[gi * DATA_W+:DATA_W] <= i_push_data[gi * DATA_W+:DATA_W];
					end
				end
				else if (chain_accept_c[gi])
					skid_vld_q[gi] <= 1'b0;
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					begin : sv2v_autoblock_2
						reg signed [31:0] s;
						for (s = 0; s < N; s = s + 1)
							begin
								chain_data_q[((gi * N) + s) * DATA_W+:DATA_W] <= 1'sb0;
								chain_vld_q[(gi * N) + s] <= 1'b0;
							end
					end
					occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] <= 1'sb0;
				end
				else begin
					if ((chain_push_c[gi] | pop_en[gi]) | drain_flush_c) begin
						begin : sv2v_autoblock_3
							reg signed [31:0] s;
							for (s = L_DEPTH - 1; s > 0; s = s - 1)
								begin
									chain_data_q[((gi * N) + s) * DATA_W+:DATA_W] <= chain_data_q[((gi * N) + (s - 1)) * DATA_W+:DATA_W];
									chain_vld_q[(gi * N) + s] <= chain_vld_q[(gi * N) + (s - 1)];
								end
						end
						if (chain_push_c[gi]) begin
							chain_data_q[(gi * N) * DATA_W+:DATA_W] <= s0_data_c[gi * DATA_W+:DATA_W];
							chain_vld_q[gi * N] <= 1'b1;
						end
						else begin
							chain_data_q[(gi * N) * DATA_W+:DATA_W] <= 1'sb0;
							chain_vld_q[gi * N] <= 1'b0;
						end
					end
					if (chain_push_c[gi] & ~pop_en[gi]) begin
						if (occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] < L_D)
							occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] <= occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] + 1'b1;
					end
					else if (~chain_push_c[gi] & pop_en[gi]) begin
						if (occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] > {$clog2(N + 1) * 1 {1'sb0}})
							occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] <= occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] - 1'b1;
					end
				end
			assign o_pop_valid[gi] = chain_vld_q[(gi * N) + (L_DEPTH - 1)];
			assign o_pop_data[gi * DATA_W+:DATA_W] = chain_data_q[((gi * N) + (L_DEPTH - 1)) * DATA_W+:DATA_W];
			assign row_empty[gi] = (occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] == {$clog2(N + 1) * 1 {1'sb0}}) & ~skid_vld_q[gi];
		end
	endgenerate
	assign o_skew_empty = &row_empty;
	initial _sv2v_0 = 0;
endmodule
module skew_fifo_wgt (
	clk,
	rst_n,
	i_push_valid,
	i_push_data,
	i_pop_ready,
	i_drain_req,
	o_push_ready,
	o_pop_valid,
	o_pop_data,
	o_skew_empty,
	o_skew_full
);
	reg _sv2v_0;
	parameter signed [31:0] N = 16;
	parameter signed [31:0] DATA_W = 8;
	input wire clk;
	input wire rst_n;
	input wire [N - 1:0] i_push_valid;
	input wire [(N * DATA_W) - 1:0] i_push_data;
	input wire [N - 1:0] i_pop_ready;
	input wire i_drain_req;
	output wire [N - 1:0] o_push_ready;
	output wire [N - 1:0] o_pop_valid;
	output wire [(N * DATA_W) - 1:0] o_pop_data;
	output wire o_skew_empty;
	output wire [N - 1:0] o_skew_full;
	reg [((N * N) * DATA_W) - 1:0] chain_data_q;
	reg [(N * N) - 1:0] chain_vld_q;
	reg [(N * $clog2(N + 1)) - 1:0] occupancy_q;
	reg [N - 1:0] skid_vld_q;
	reg [(N * DATA_W) - 1:0] skid_data_q;
	reg [N - 1:0] pop_en;
	wire [N - 1:0] row_empty;
	wire [N - 1:0] chain_full_c;
	wire [N - 1:0] chain_accept_c;
	wire [N - 1:0] s0_vld_c;
	wire [(N * DATA_W) - 1:0] s0_data_c;
	wire [N - 1:0] chain_push_c;
	always @(*) begin
		if (_sv2v_0)
			;
		begin : sv2v_autoblock_1
			reg signed [31:0] i;
			for (i = 0; i < N; i = i + 1)
				pop_en[i] = i_pop_ready[i] & o_pop_valid[i];
		end
	end
	assign chain_full_c[0] = 1'b0;
	assign chain_accept_c[0] = 1'b1;
	assign s0_vld_c[0] = 1'b0;
	assign s0_data_c[0+:DATA_W] = 1'sb0;
	assign chain_push_c[0] = 1'b0;
	assign o_push_ready[0] = 1'b1;
	assign o_pop_valid[0] = i_push_valid[0];
	assign o_pop_data[0+:DATA_W] = i_push_data[0+:DATA_W];
	assign o_skew_full[0] = 1'b0;
	assign row_empty[0] = 1'b1;
	genvar _gv_gi_2;
	function automatic signed [$clog2(N + 1) - 1:0] sv2v_cast_54CAC_signed;
		input reg signed [$clog2(N + 1) - 1:0] inp;
		sv2v_cast_54CAC_signed = inp;
	endfunction
	generate
		for (_gv_gi_2 = 1; _gv_gi_2 < N; _gv_gi_2 = _gv_gi_2 + 1) begin : gen_row
			localparam gi = _gv_gi_2;
			localparam signed [31:0] L_DEPTH = gi;
			localparam [$clog2(N + 1) - 1:0] L_D = sv2v_cast_54CAC_signed(gi);
			assign chain_full_c[gi] = occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] == L_D;
			assign chain_accept_c[gi] = ~chain_vld_q[(gi * N) + (L_DEPTH - 1)] | pop_en[gi];
			assign s0_vld_c[gi] = skid_vld_q[gi] | i_push_valid[gi];
			assign s0_data_c[gi * DATA_W+:DATA_W] = (skid_vld_q[gi] ? skid_data_q[gi * DATA_W+:DATA_W] : i_push_data[gi * DATA_W+:DATA_W]);
			assign chain_push_c[gi] = s0_vld_c[gi] & chain_accept_c[gi];
			assign o_push_ready[gi] = ~skid_vld_q[gi] & ~i_drain_req;
			assign o_skew_full[gi] = chain_full_c[gi];
			wire drain_flush_c;
			if (L_DEPTH > 1) begin : gen_drain_flush
				assign drain_flush_c = (i_drain_req & ~chain_vld_q[(gi * N) + (L_DEPTH - 1)]) & |chain_vld_q[(gi * N) + ((L_DEPTH - 2) >= 0 ? L_DEPTH - 2 : ((L_DEPTH - 2) + ((L_DEPTH - 2) >= 0 ? L_DEPTH - 1 : 3 - L_DEPTH)) - 1)-:((L_DEPTH - 2) >= 0 ? L_DEPTH - 1 : 3 - L_DEPTH)];
			end
			else begin : gen_drain_flush
				assign drain_flush_c = 1'b0;
			end
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					skid_vld_q[gi] <= 1'b0;
					skid_data_q[gi * DATA_W+:DATA_W] <= 1'sb0;
				end
				else if (!skid_vld_q[gi]) begin
					if (i_push_valid[gi] & ~chain_accept_c[gi]) begin
						skid_vld_q[gi] <= 1'b1;
						skid_data_q[gi * DATA_W+:DATA_W] <= i_push_data[gi * DATA_W+:DATA_W];
					end
				end
				else if (chain_accept_c[gi])
					skid_vld_q[gi] <= 1'b0;
			always @(posedge clk or negedge rst_n)
				if (!rst_n) begin
					begin : sv2v_autoblock_2
						reg signed [31:0] s;
						for (s = 0; s < N; s = s + 1)
							begin
								chain_data_q[((gi * N) + s) * DATA_W+:DATA_W] <= 1'sb0;
								chain_vld_q[(gi * N) + s] <= 1'b0;
							end
					end
					occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] <= 1'sb0;
				end
				else begin
					if ((chain_push_c[gi] | pop_en[gi]) | drain_flush_c) begin
						begin : sv2v_autoblock_3
							reg signed [31:0] s;
							for (s = L_DEPTH - 1; s > 0; s = s - 1)
								begin
									chain_data_q[((gi * N) + s) * DATA_W+:DATA_W] <= chain_data_q[((gi * N) + (s - 1)) * DATA_W+:DATA_W];
									chain_vld_q[(gi * N) + s] <= chain_vld_q[(gi * N) + (s - 1)];
								end
						end
						if (chain_push_c[gi]) begin
							chain_data_q[(gi * N) * DATA_W+:DATA_W] <= s0_data_c[gi * DATA_W+:DATA_W];
							chain_vld_q[gi * N] <= 1'b1;
						end
						else begin
							chain_data_q[(gi * N) * DATA_W+:DATA_W] <= 1'sb0;
							chain_vld_q[gi * N] <= 1'b0;
						end
					end
					if (chain_push_c[gi] & ~pop_en[gi]) begin
						if (occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] < L_D)
							occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] <= occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] + 1'b1;
					end
					else if (~chain_push_c[gi] & pop_en[gi]) begin
						if (occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] > {$clog2(N + 1) * 1 {1'sb0}})
							occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] <= occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] - 1'b1;
					end
				end
			assign o_pop_valid[gi] = chain_vld_q[(gi * N) + (L_DEPTH - 1)];
			assign o_pop_data[gi * DATA_W+:DATA_W] = chain_data_q[((gi * N) + (L_DEPTH - 1)) * DATA_W+:DATA_W];
			assign row_empty[gi] = (occupancy_q[gi * $clog2(N + 1)+:$clog2(N + 1)] == {$clog2(N + 1) * 1 {1'sb0}}) & ~skid_vld_q[gi];
		end
	endgenerate
	assign o_skew_empty = &row_empty;
	initial _sv2v_0 = 0;
endmodule
module tile_ctrl_fsm (
	clk,
	rst_n,
	i_enable,
	i_tile_start,
	i_tile_abort,
	i_mode_select,
	i_fill_complete,
	i_agu_last_addr,
	i_skew_empty,
	i_sa_ready_any,
	o_tile_busy,
	o_tile_done,
	o_irq,
	o_agu_tile_start,
	o_agu_mode,
	o_skew_drain_req,
	o_buffer_toggle_pulse
);
	reg _sv2v_0;
	parameter signed [31:0] N = 16;
	input wire clk;
	input wire rst_n;
	input wire i_enable;
	input wire i_tile_start;
	input wire i_tile_abort;
	input wire [1:0] i_mode_select;
	input wire i_fill_complete;
	input wire i_agu_last_addr;
	input wire [1:0] i_skew_empty;
	input wire i_sa_ready_any;
	output reg o_tile_busy;
	output reg o_tile_done;
	output reg o_irq;
	output reg o_agu_tile_start;
	output reg [1:0] o_agu_mode;
	output reg o_skew_drain_req;
	output reg o_buffer_toggle_pulse;
	reg [2:0] state_q;
	reg [2:0] state_d;
	localparam signed [31:0] L_DRAIN_W = 6;
	reg [5:0] drain_counter_q;
	reg [5:0] drain_counter_d;
	reg [2:0] abort_timer_q;
	reg [2:0] abort_timer_d;
	reg [1:0] mode_latched_q;
	reg [1:0] mode_latched_d;
	wire unused_sa_ready;
	assign unused_sa_ready = i_sa_ready_any;
	function automatic signed [5:0] sv2v_cast_6_signed;
		input reg signed [5:0] inp;
		sv2v_cast_6_signed = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		state_d = state_q;
		drain_counter_d = drain_counter_q;
		abort_timer_d = abort_timer_q;
		mode_latched_d = mode_latched_q;
		(* full_case, parallel_case *)
		case (state_q)
			3'd0:
				if (i_tile_abort) begin
					state_d = 3'd6;
					abort_timer_d = 1'sb0;
				end
				else if (i_enable && i_tile_start) begin
					state_d = 3'd1;
					mode_latched_d = i_mode_select;
				end
			3'd1:
				if (i_tile_abort) begin
					state_d = 3'd6;
					abort_timer_d = 1'sb0;
				end
				else
					state_d = 3'd2;
			3'd2:
				if (i_tile_abort) begin
					state_d = 3'd6;
					abort_timer_d = 1'sb0;
				end
				else if (i_fill_complete)
					state_d = 3'd3;
			3'd3:
				if (i_tile_abort) begin
					state_d = 3'd6;
					abort_timer_d = 1'sb0;
				end
				else if (i_agu_last_addr) begin
					state_d = 3'd4;
					drain_counter_d = sv2v_cast_6_signed((2 * N) + 15);
				end
			3'd4:
				if (i_tile_abort) begin
					state_d = 3'd6;
					abort_timer_d = 1'sb0;
				end
				else begin
					if (drain_counter_q > 0)
						drain_counter_d = drain_counter_q - 1'b1;
					if ((drain_counter_q == {6 {1'sb0}}) && (i_skew_empty == 2'b11))
						state_d = 3'd5;
				end
			3'd5: state_d = 3'd0;
			3'd6:
				if (abort_timer_q < 3'd4)
					abort_timer_d = abort_timer_q + 1'b1;
				else
					state_d = 3'd0;
			default: state_d = 3'd0;
		endcase
	end
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			state_q <= 3'd0;
			drain_counter_q <= 1'sb0;
			abort_timer_q <= 1'sb0;
			mode_latched_q <= 1'sb0;
		end
		else begin
			state_q <= state_d;
			drain_counter_q <= drain_counter_d;
			abort_timer_q <= abort_timer_d;
			mode_latched_q <= mode_latched_d;
		end
	always @(*) begin
		if (_sv2v_0)
			;
		o_tile_busy = state_q != 3'd0;
		o_tile_done = state_q == 3'd5;
		o_irq = state_q == 3'd5;
		o_agu_tile_start = state_q == 3'd1;
		o_agu_mode = mode_latched_q;
		o_skew_drain_req = state_q == 3'd4;
		o_buffer_toggle_pulse = state_q == 3'd5;
	end
	initial _sv2v_0 = 0;
endmodule
module tiling_engine_top (
	clk,
	rst_n,
	i_psel,
	i_penable,
	i_pwrite,
	i_paddr,
	i_pwdata,
	o_prdata,
	o_pready,
	i_tile_abort,
	o_tile_done,
	o_tile_busy,
	o_buffer_idx,
	o_irq,
	i_sa_act_ready,
	o_sa_act_valid,
	o_sa_act_data,
	i_sa_wgt_ready,
	o_sa_wgt_valid,
	o_sa_wgt_data,
	i_sa_out_valid,
	i_sa_out_data,
	o_sa_out_ready,
	i_fill_valid,
	o_fill_ready,
	i_fill_target,
	i_fill_bank_idx,
	i_fill_addr,
	i_fill_wdata,
	i_fill_we,
	o_fill_rdata,
	o_fill_done
);
	reg _sv2v_0;
	parameter signed [31:0] N = 16;
	parameter signed [31:0] DATA_W = 8;
	parameter signed [31:0] ACC_W = 32;
	parameter signed [31:0] ADDR_W = 16;
	parameter signed [31:0] STRIDE_W = 32;
	parameter signed [31:0] BOUND_W = 12;
	input wire clk;
	input wire rst_n;
	input wire i_psel;
	input wire i_penable;
	input wire i_pwrite;
	input wire [11:0] i_paddr;
	input wire [31:0] i_pwdata;
	output wire [31:0] o_prdata;
	output wire o_pready;
	input wire i_tile_abort;
	output wire o_tile_done;
	output wire o_tile_busy;
	output wire o_buffer_idx;
	output wire o_irq;
	input wire [N - 1:0] i_sa_act_ready;
	output wire [N - 1:0] o_sa_act_valid;
	output wire [(N * DATA_W) - 1:0] o_sa_act_data;
	input wire [N - 1:0] i_sa_wgt_ready;
	output wire [N - 1:0] o_sa_wgt_valid;
	output wire [(N * DATA_W) - 1:0] o_sa_wgt_data;
	input wire [N - 1:0] i_sa_out_valid;
	input wire [(N * ACC_W) - 1:0] i_sa_out_data;
	output wire [N - 1:0] o_sa_out_ready;
	input wire i_fill_valid;
	output wire o_fill_ready;
	input wire [1:0] i_fill_target;
	input wire [3:0] i_fill_bank_idx;
	input wire [ADDR_W - 1:0] i_fill_addr;
	input wire [31:0] i_fill_wdata;
	input wire i_fill_we;
	output reg [31:0] o_fill_rdata;
	output wire o_fill_done;
	wire ctrl_enable;
	wire ctrl_tile_start;
	wire ctrl_irq_en;
	wire [1:0] mode_dataflow;
	wire [BOUND_W - 1:0] tile_M;
	wire [BOUND_W - 1:0] tile_N;
	wire [BOUND_W - 1:0] tile_K;
	wire [BOUND_W - 1:0] tile_batch;
	wire [STRIDE_W - 1:0] act_base;
	wire [STRIDE_W - 1:0] act_stride_m;
	wire [STRIDE_W - 1:0] act_stride_k;
	wire [STRIDE_W - 1:0] act_stride_batch;
	wire [STRIDE_W - 1:0] wgt_base;
	wire [STRIDE_W - 1:0] wgt_stride_k;
	wire [STRIDE_W - 1:0] wgt_stride_n;
	wire [STRIDE_W - 1:0] wgt_stride_batch;
	wire [STRIDE_W - 1:0] out_base;
	wire [STRIDE_W - 1:0] out_stride_m;
	wire [STRIDE_W - 1:0] out_stride_n;
	wire [STRIDE_W - 1:0] out_stride_batch;
	wire fsm_agu_tile_start;
	wire [1:0] fsm_agu_mode;
	wire fsm_skew_drain_req;
	wire fsm_buffer_toggle_pulse;
	wire [(N * ADDR_W) - 1:0] agu_act_addr;
	wire [(N * ADDR_W) - 1:0] agu_wgt_addr;
	wire [(N * ADDR_W) - 1:0] agu_out_addr;
	wire [N - 1:0] agu_act_valid;
	wire [N - 1:0] agu_wgt_valid;
	wire [N - 1:0] agu_out_valid;
	wire agu_last_addr_pulse;
	wire agu_busy;
	wire [N - 1:0] skew_act_full;
	wire [N - 1:0] skew_wgt_full;
	wire skew_act_empty;
	wire skew_wgt_empty;
	wire [N - 1:0] skew_act_push_ready;
	wire [N - 1:0] skew_wgt_push_ready;
	wire [(N * DATA_W) - 1:0] sram_act_rdata;
	wire [(N * DATA_W) - 1:0] sram_wgt_rdata;
	wire [(N * ACC_W) - 1:0] sram_out_fill_rdata;
	wire [(N * DATA_W) - 1:0] mux_act_data;
	wire [(N * DATA_W) - 1:0] mux_wgt_data;
	wire [N - 1:0] mux_act_valid;
	wire [N - 1:0] mux_wgt_valid;
	wire compute_buf_idx;
	wire fill_buf_idx_sig;
	reg [N - 1:0] fill_act_ce;
	reg [N - 1:0] fill_act_we;
	reg [(N * ADDR_W) - 1:0] fill_act_addr;
	reg [(N * DATA_W) - 1:0] fill_act_wdata;
	reg [N - 1:0] fill_wgt_ce;
	reg [N - 1:0] fill_wgt_we;
	reg [(N * ADDR_W) - 1:0] fill_wgt_addr;
	reg [(N * DATA_W) - 1:0] fill_wgt_wdata;
	reg [N - 1:0] fill_out_ce;
	reg [(N * ADDR_W) - 1:0] fill_out_addr_bus;
	reg [N - 1:0] act_ce_d1;
	reg [N - 1:0] wgt_ce_d1;
	reg fill_arrived_q;
	wire fill_complete;
	assign o_buffer_idx = compute_buf_idx;
	assign o_fill_ready = 1'b1;
	assign fill_complete = fill_arrived_q | i_fill_valid;
	assign o_fill_done = i_fill_valid;
	always @(posedge clk or negedge rst_n)
		if (!rst_n)
			fill_arrived_q <= 1'b0;
		else if (i_fill_valid)
			fill_arrived_q <= 1'b1;
		else if (o_tile_done)
			fill_arrived_q <= 1'b0;
	wire unused_ctrl_irq_en;
	assign unused_ctrl_irq_en = ctrl_irq_en;
	wire unused_agu_busy;
	assign unused_agu_busy = agu_busy;
	wire [N - 1:0] unused_agu_out_valid;
	assign unused_agu_out_valid = agu_out_valid;
	function automatic signed [3:0] sv2v_cast_4_signed;
		input reg signed [3:0] inp;
		sv2v_cast_4_signed = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		o_fill_rdata = 1'sb0;
		begin : sv2v_autoblock_1
			reg signed [31:0] k;
			for (k = 0; k < N; k = k + 1)
				if ((i_fill_bank_idx == sv2v_cast_4_signed(k)) && (i_fill_target == 2'd2))
					o_fill_rdata = sram_out_fill_rdata[k * ACC_W+:ACC_W];
		end
	end
	always @(*) begin
		if (_sv2v_0)
			;
		fill_act_ce = 1'sb0;
		fill_act_we = 1'sb0;
		fill_act_addr = 1'sb0;
		fill_act_wdata = 1'sb0;
		fill_wgt_ce = 1'sb0;
		fill_wgt_we = 1'sb0;
		fill_wgt_addr = 1'sb0;
		fill_wgt_wdata = 1'sb0;
		fill_out_ce = 1'sb0;
		fill_out_addr_bus = 1'sb0;
		begin : sv2v_autoblock_2
			reg signed [31:0] k;
			for (k = 0; k < N; k = k + 1)
				if (i_fill_valid && (i_fill_bank_idx == sv2v_cast_4_signed(k))) begin
					if (i_fill_target == 2'd0) begin
						fill_act_ce[k] = 1'b1;
						fill_act_we[k] = i_fill_we;
						fill_act_addr[k * ADDR_W+:ADDR_W] = i_fill_addr;
						fill_act_wdata[k * DATA_W+:DATA_W] = i_fill_wdata[DATA_W - 1:0];
					end
					if (i_fill_target == 2'd1) begin
						fill_wgt_ce[k] = 1'b1;
						fill_wgt_we[k] = i_fill_we;
						fill_wgt_addr[k * ADDR_W+:ADDR_W] = i_fill_addr;
						fill_wgt_wdata[k * DATA_W+:DATA_W] = i_fill_wdata[DATA_W - 1:0];
					end
					if (i_fill_target == 2'd2) begin
						fill_out_ce[k] = 1'b1;
						fill_out_addr_bus[k * ADDR_W+:ADDR_W] = i_fill_addr;
					end
				end
		end
	end
	always @(posedge clk or negedge rst_n)
		if (!rst_n) begin
			act_ce_d1 <= 1'sb0;
			wgt_ce_d1 <= 1'sb0;
		end
		else begin
			act_ce_d1 <= agu_act_valid;
			wgt_ce_d1 <= agu_wgt_valid;
		end
	apb_regfile u_apb_regfile(
		.clk(clk),
		.rst_n(rst_n),
		.i_psel(i_psel),
		.i_penable(i_penable),
		.i_pwrite(i_pwrite),
		.i_paddr(i_paddr),
		.i_pwdata(i_pwdata),
		.o_prdata(o_prdata),
		.o_pready(o_pready),
		.i_configure_pulse(fsm_agu_tile_start),
		.i_tile_busy(o_tile_busy),
		.i_status_done(o_tile_done),
		.i_status_error(1'b0),
		.i_status_buffer_idx(compute_buf_idx),
		.o_ctrl_enable(ctrl_enable),
		.o_ctrl_tile_start(ctrl_tile_start),
		.o_ctrl_irq_en(ctrl_irq_en),
		.o_mode_dataflow(mode_dataflow),
		.o_tile_M(tile_M),
		.o_tile_N(tile_N),
		.o_tile_K(tile_K),
		.o_tile_batch(tile_batch),
		.o_act_base(act_base),
		.o_act_stride_m(act_stride_m),
		.o_act_stride_k(act_stride_k),
		.o_act_stride_batch(act_stride_batch),
		.o_wgt_base(wgt_base),
		.o_wgt_stride_k(wgt_stride_k),
		.o_wgt_stride_n(wgt_stride_n),
		.o_wgt_stride_batch(wgt_stride_batch),
		.o_out_base(out_base),
		.o_out_stride_m(out_stride_m),
		.o_out_stride_n(out_stride_n),
		.o_out_stride_batch(out_stride_batch)
	);
	tile_ctrl_fsm #(.N(N)) u_tile_ctrl_fsm(
		.clk(clk),
		.rst_n(rst_n),
		.i_enable(ctrl_enable),
		.i_tile_start(ctrl_tile_start),
		.i_tile_abort(i_tile_abort),
		.i_mode_select(mode_dataflow),
		.i_fill_complete(fill_complete),
		.i_agu_last_addr(agu_last_addr_pulse),
		.i_skew_empty({skew_wgt_empty, skew_act_empty}),
		.i_sa_ready_any(|i_sa_act_ready),
		.o_tile_busy(o_tile_busy),
		.o_tile_done(o_tile_done),
		.o_irq(o_irq),
		.o_agu_tile_start(fsm_agu_tile_start),
		.o_agu_mode(fsm_agu_mode),
		.o_skew_drain_req(fsm_skew_drain_req),
		.o_buffer_toggle_pulse(fsm_buffer_toggle_pulse)
	);
	agu #(
		.N(N),
		.ADDR_W(ADDR_W),
		.STRIDE_W(STRIDE_W),
		.BOUND_W(BOUND_W)
	) u_agu(
		.clk(clk),
		.rst_n(rst_n),
		.i_tile_start(fsm_agu_tile_start),
		.i_mode_select(fsm_agu_mode),
		.i_tile_bound_M(tile_M),
		.i_tile_bound_N(tile_N),
		.i_tile_bound_K(tile_K),
		.i_tile_bound_batch(tile_batch),
		.i_act_base(act_base),
		.i_wgt_base(wgt_base),
		.i_out_base(out_base),
		.i_act_stride_M(act_stride_m),
		.i_act_stride_K(act_stride_k),
		.i_act_stride_batch(act_stride_batch),
		.i_wgt_stride_K(wgt_stride_k),
		.i_wgt_stride_N(wgt_stride_n),
		.i_wgt_stride_batch(wgt_stride_batch),
		.i_out_stride_M(out_stride_m),
		.i_out_stride_N(out_stride_n),
		.i_out_stride_batch(out_stride_batch),
		.i_skew_act_full(skew_act_full),
		.i_skew_wgt_full(skew_wgt_full),
		.i_fifo_act_push_ready(skew_act_push_ready),
		.i_fifo_wgt_push_ready(skew_wgt_push_ready),
		.i_drain_active(fsm_skew_drain_req),
		.o_act_addr(agu_act_addr),
		.o_wgt_addr(agu_wgt_addr),
		.o_out_addr(agu_out_addr),
		.o_act_addr_valid(agu_act_valid),
		.o_wgt_addr_valid(agu_wgt_valid),
		.o_out_addr_valid(agu_out_valid),
		.o_last_addr_pulse(agu_last_addr_pulse),
		.o_agu_busy(agu_busy)
	);
	buffer_toggle u_buffer_toggle(
		.clk(clk),
		.rst_n(rst_n),
		.i_compute_toggle(fsm_buffer_toggle_pulse),
		.i_fill_done(fill_complete),
		.o_compute_buf_idx(compute_buf_idx),
		.o_fill_buf_idx(fill_buf_idx_sig)
	);
	sram_act_bank_group #(
		.N(N),
		.DATA_W(DATA_W),
		.ADDR_W(ADDR_W)
	) u_sram_act_bank_group(
		.clk(clk),
		.rst_n(rst_n),
		.i_compute_ce(agu_act_valid),
		.i_compute_addr(agu_act_addr),
		.o_compute_rdata(sram_act_rdata),
		.i_fill_ce(fill_act_ce),
		.i_fill_we(fill_act_we),
		.i_fill_addr(fill_act_addr),
		.i_fill_wdata(fill_act_wdata),
		.i_compute_buf_idx(compute_buf_idx),
		.i_fill_buf_idx(fill_buf_idx_sig)
	);
	sram_wgt_bank_group #(
		.N(N),
		.DATA_W(DATA_W),
		.ADDR_W(ADDR_W)
	) u_sram_wgt_bank_group(
		.clk(clk),
		.rst_n(rst_n),
		.i_compute_ce(agu_wgt_valid),
		.i_compute_addr(agu_wgt_addr),
		.o_compute_rdata(sram_wgt_rdata),
		.i_fill_ce(fill_wgt_ce),
		.i_fill_we(fill_wgt_we),
		.i_fill_addr(fill_wgt_addr),
		.i_fill_wdata(fill_wgt_wdata),
		.i_compute_buf_idx(compute_buf_idx),
		.i_fill_buf_idx(fill_buf_idx_sig)
	);
	sram_out_bank_group #(
		.N(N),
		.ACC_W(ACC_W),
		.ADDR_W(ADDR_W)
	) u_sram_out_bank_group(
		.clk(clk),
		.rst_n(rst_n),
		.i_sa_valid(i_sa_out_valid),
		.i_sa_data(i_sa_out_data),
		.i_sa_waddr(agu_out_addr),
		.o_sa_ready(o_sa_out_ready),
		.i_fill_ce(fill_out_ce),
		.i_fill_addr(fill_out_addr_bus),
		.o_fill_rdata(sram_out_fill_rdata),
		.i_compute_buf_idx(compute_buf_idx),
		.i_fill_buf_idx(fill_buf_idx_sig)
	);
	bank_rd_mux_act #(
		.N(N),
		.DATA_W(DATA_W)
	) u_bank_rd_mux_act(
		.clk(clk),
		.rst_n(rst_n),
		.i_rdata(sram_act_rdata),
		.i_rvalid(act_ce_d1),
		.o_data(mux_act_data),
		.o_valid(mux_act_valid)
	);
	bank_rd_mux_wgt #(
		.N(N),
		.DATA_W(DATA_W)
	) u_bank_rd_mux_wgt(
		.clk(clk),
		.rst_n(rst_n),
		.i_rdata(sram_wgt_rdata),
		.i_rvalid(wgt_ce_d1),
		.o_data(mux_wgt_data),
		.o_valid(mux_wgt_valid)
	);
	skew_fifo_act #(
		.N(N),
		.DATA_W(DATA_W)
	) u_skew_fifo_act(
		.clk(clk),
		.rst_n(rst_n),
		.i_push_valid(mux_act_valid),
		.i_push_data(mux_act_data),
		.i_pop_ready(i_sa_act_ready),
		.i_drain_req(fsm_skew_drain_req),
		.o_push_ready(skew_act_push_ready),
		.o_pop_valid(o_sa_act_valid),
		.o_pop_data(o_sa_act_data),
		.o_skew_empty(skew_act_empty),
		.o_skew_full(skew_act_full)
	);
	skew_fifo_wgt #(
		.N(N),
		.DATA_W(DATA_W)
	) u_skew_fifo_wgt(
		.clk(clk),
		.rst_n(rst_n),
		.i_push_valid(mux_wgt_valid),
		.i_push_data(mux_wgt_data),
		.i_pop_ready(i_sa_wgt_ready),
		.i_drain_req(fsm_skew_drain_req),
		.o_push_ready(skew_wgt_push_ready),
		.o_pop_valid(o_sa_wgt_valid),
		.o_pop_data(o_sa_wgt_data),
		.o_skew_empty(skew_wgt_empty),
		.o_skew_full(skew_wgt_full)
	);
	initial _sv2v_0 = 0;
endmodule