// Standalone Verilator check of TrapEntryMEvent / TrapEntryHSEvent tval2FromSatpFlush
// (CSREvent.scala#L76-L116, TrapEntryMEvent.scala#L50-L58,#L102-L114,#L145,
//  TrapEntryHSEvent.scala#L52-L60,#L104-L116,#L148 @ 97cca814d9544c914661faabae0d68ea77ebefa3)
module trap_entry_gpa_model #(parameter bit FIX = 1'b0) (
  input  logic        is_virtual,
  input  logic [3:0]  old_vsatp_mode, // 0: Bare, 8: Sv39, 9: Sv48
  input  logic [3:0]  cur_vsatp_mode, // 0: Bare, 8: Sv39, 9: Sv48
  input  logic [3:0]  hgatp_mode,     // 0: Bare, 8: Sv39x4, 9: Sv48x4
  input  logic        satp_flush_first_fetch_fault,
  input  logic        fetch_cross_page,
  input  logic [49:0] trap_pc_gpa,
  output logic [63:0] mtval2_out
);
  wire is_bare   = is_virtual && (old_vsatp_mode == 4'd0) && (hgatp_mode == 4'd0);
  wire is_sv39   = is_virtual && (old_vsatp_mode == 4'd8);
  wire is_sv48   = is_virtual && (old_vsatp_mode == 4'd9);
  wire is_sv39x4 = is_virtual && (old_vsatp_mode == 4'd0) && (hgatp_mode == 4'd8);
  wire is_sv48x4 = is_virtual && (old_vsatp_mode == 4'd0) && (hgatp_mode == 4'd9);

  wire [63:0] gen_trap_va =
      (is_bare   ? {16'd0, trap_pc_gpa[47:0]} : 64'd0) |
      (is_sv39   ? {{24{trap_pc_gpa[39]}}, trap_pc_gpa[39:0]} : 64'd0) |
      (is_sv39x4 ? {22'd0, trap_pc_gpa[41:0]} : 64'd0) |
      (is_sv48   ? {{15{trap_pc_gpa[48]}}, trap_pc_gpa[48:0]} : 64'd0) |
      (is_sv48x4 ? {13'd0, trap_pc_gpa[49:0]} : 64'd0);

  wire [63:0] tval2_normal = fetch_cross_page ? ({14'd0, trap_pc_gpa} + 64'd2) : {14'd0, trap_pc_gpa};
  wire [63:0] tval2_flush  = fetch_cross_page ? (gen_trap_va + 64'd2)          : gen_trap_va;

  wire use_flush_va = FIX ? (satp_flush_first_fetch_fault && (cur_vsatp_mode == 4'd0))
                          : satp_flush_first_fetch_fault;

  assign mtval2_out = (use_flush_va ? tval2_flush : tval2_normal) >> 2;
endmodule

module tb_trap_gpa;
  logic [3:0]  cur_mode;
  logic        satp_flush;
  logic [49:0] gpa;
  logic [63:0] orig_tval2, fix_tval2;

  trap_entry_gpa_model #(.FIX(0)) u_orig (
    .is_virtual(1'b1), .old_vsatp_mode(4'd8), .cur_vsatp_mode(cur_mode), .hgatp_mode(4'd8),
    .satp_flush_first_fetch_fault(satp_flush), .fetch_cross_page(1'b0),
    .trap_pc_gpa(gpa), .mtval2_out(orig_tval2)
  );
  trap_entry_gpa_model #(.FIX(1)) u_fix (
    .is_virtual(1'b1), .old_vsatp_mode(4'd8), .cur_vsatp_mode(cur_mode), .hgatp_mode(4'd8),
    .satp_flush_first_fetch_fault(satp_flush), .fetch_cross_page(1'b0),
    .trap_pc_gpa(gpa), .mtval2_out(fix_tval2)
  );

  task automatic chk(input string label, input logic [3:0] cm, input logic flush, input logic [49:0] g, input logic [63:0] exp);
    cur_mode = cm; satp_flush = flush; gpa = g; #1;
    $display("%-44s orig=0x%016x fix=0x%016x exp=0x%016x %s",
             label, orig_tval2, fix_tval2, exp,
             (orig_tval2 != exp && fix_tval2 == exp) ? "<-- ORIG BUG / FIX OK" : "");
  endtask

  initial begin
    chk("Sv39 (no satp flush) GPA=0x080_0000_1000",   4'd8, 1'b0, 50'h0_80_0000_1000, 64'h0000_0020_0000_0400);
    chk("Sv39->Sv39 flush     GPA=0x080_0000_1000",   4'd8, 1'b1, 50'h0_80_0000_1000, 64'h0000_0020_0000_0400);
    chk("Sv39->Sv39 flush     GPA=0x100_0000_1000",   4'd8, 1'b1, 50'h1_00_0000_1000, 64'h0000_0040_0000_0400);
    chk("Sv39->Bare flush (#6058) PC=0xffc0_8000_0004", 4'd0, 1'b1, 50'h3_ffc0_8000_0004, 64'h3fff_fff0_2000_0001);
    $finish;
  end
endmodule
