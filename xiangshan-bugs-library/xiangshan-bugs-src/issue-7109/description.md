An explicit minstret write takes effect before the ROB reports the writing instruction's retirement. Its delayed retirement increment previously added one to the newly written value.

Keep a pending write flag across cycles with zero retirements. CSR writes serialize with older and younger instructions, so the first nonzero retirement batch contains only the writing instruction. Suppress that increment and clear the flag even when mcountinhibit.IR is set. This implements the same-instruction override required by Zicsr section 4.2.1.1.

For mhpmcounter3 through mhpmcounter31, report overflow only when an enabled hardware increment actually updates the counter. An explicit write can override the increment while the combinational adder still produces a carry. Gate that carry with the hardware increment enable to prevent a false OF update or overflow interrupt request, as required by Sscofpmf section 8.9.1.
