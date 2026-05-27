// template_module.sv — Template demonstrating project coding conventions
// Style: lowRISC SV Style Guide + project overrides (i_/o_ prefix, {domain}_clk/rst_n)
module template_module
  import template_module_pkg::*;
#(
  parameter int DATA_WIDTH = 32
) (
  input  logic                  sys_clk,       // Clock: {domain}_clk format
  input  logic                  sys_rst_n,     // Reset: {domain}_rst_n format
  input  logic [DATA_WIDTH-1:0] i_data,        // Input: i_ prefix
  input  logic                  i_valid,       // Input: i_ prefix
  output logic [DATA_WIDTH-1:0] o_result,      // Output: o_ prefix
  output logic                  o_ready        // Output: o_ prefix
);
  // Use logic only (no reg/wire), typedef enum for FSM, u_ instance prefix, gen_ generate prefix
endmodule
