OUTPUT_ARCH(riscv)
ENTRY(_start)

PHDRS
{
  text PT_LOAD FLAGS(5);
  data0 PT_LOAD FLAGS(6);
  data1 PT_LOAD FLAGS(6);
  data2 PT_LOAD FLAGS(6);
  data3 PT_LOAD FLAGS(6);
  data4 PT_LOAD FLAGS(6);
  data5 PT_LOAD FLAGS(6);
}

SECTIONS
{
  . = 0x80000000;
  text0 : { KEEP(*(text0)) } :text
  . = 0x80023000;
  data0 : { KEEP(*(data0)) } :data0
  . = 0x80028000;
  data1 : { KEEP(*(data1)) } :data1
  . = 0x80030000;
  data2 : { KEEP(*(data2)) } :data2
  . = 0x8003f000;
  data3 : { KEEP(*(data3)) } :data3
  . = 0x80201000;
  data4 : { KEEP(*(data4)) } :data4
  . = 0x80202000;
  data5 : { KEEP(*(data5)) } :data5
  /DISCARD/ : { *(.riscv.attributes) *(.comment) *(.note*) *(.eh_frame*) }
}
