/* Loads of every size at every aligned offset, signed and unsigned, from data with both signs.
   No instruction uses a loaded value in the very next instruction, so no stall is needed. */
#include "riscv_test.h"

  .section .text.init
  .globl _start
_start:
  li x4, 1
1:
  auipc x5, %pcrel_hi(data)
2:
  auipc x6, %pcrel_hi(tohost)
  addi x5, x5, %pcrel_lo(1b)
  addi x6, x6, %pcrel_lo(2b)

  lb x10, 0(x5)
  lb x10, 1(x5)
  lb x10, 2(x5)
  lb x10, 3(x5)
  lb x10, 4(x5)
  lb x10, 5(x5)
  lb x10, 6(x5)
  lb x10, 7(x5)

  lbu x10, 0(x5)
  lbu x10, 1(x5)
  lbu x10, 2(x5)
  lbu x10, 3(x5)
  lbu x10, 4(x5)
  lbu x10, 5(x5)
  lbu x10, 6(x5)
  lbu x10, 7(x5)

  lh x10, 0(x5)
  lh x10, 2(x5)
  lh x10, 4(x5)
  lh x10, 6(x5)

  lhu x10, 0(x5)
  lhu x10, 2(x5)
  lhu x10, 4(x5)
  lhu x10, 6(x5)

  lw x10, 0(x5)
  lw x10, 4(x5)
  lw x10, 8(x5)
  lw x10, 12(x5)

  lwu x10, 0(x5)
  lwu x10, 4(x5)
  lwu x10, 8(x5)
  lwu x10, 12(x5)

  ld x10, 0(x5)
  ld x10, 8(x5)

  ld x11, 0(x5)
  nop
  add x12, x11, x11
  add x13, x11, x12

3:
  sw x4, 0(x6)
  nop
  nop
  nop
  nop
  j 3b

  .data
RVTEST_DATA_BEGIN
data:
  .dword 0x80f17e6d9c8b7a05
  .dword 0x7123456789abcdef
RVTEST_DATA_END
