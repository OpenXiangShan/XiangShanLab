/* End-of-test convention for the XiangShan difftest emu + NEMU.
 *
 * 1. The custom instruction 0x0005006b ("xstrap" / nemu_trap: opcode 0x6b, funct3 0, rs1 = a0, rd = x0;
 *    CustomInstructions.scala: 000000000000 rs1 000 00000 1101011) ends the simulation when it COMMITS.
 * 2. The emu prints "HIT GOOD TRAP" for EVERY committed xstrap, whatever a0 holds: the DUT's trap
 *    code is the ALU result of the xstrap uop, which is always 0 (ALUOpType.xstrap = 111_1111 selects no result).
 *    "HIT BAD TRAP" therefore cannot be produced by a0 != 0.  run.sh reads the code from the commit trace:
 *    the last committed write to a0 (XS_END below is the only place where this program writes a0).
 * 3. Difftest sees instruction commits 3 cycles late but the trap at once, so the commits of the last ~3 cycles
 *    before the trap (up to two dozen instructions) are neither traced nor compared.  The serialising `fence`
 *    instructions below drain that pipeline, so everything before XS_END is really checked.
 *    (fence = 0x0ff0000f is legal in every privilege mode and has no architectural effect.)
 */
#define XS_TRAP        .word 0x0005006b
#define XS_END(code)   fence; li a0, code; fence; fence; fence; fence; XS_TRAP; 1: j 1b
#define XS_PASS        XS_END(0)
#define XS_FAIL        XS_END(1)
/* UARTLite (SimMMIO, AXI4UART): a byte stored to 0x4060_0004 is printed on the emu's stdout */
#define UART_TX        0x40600004
