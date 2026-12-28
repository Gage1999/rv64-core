/* Stores of every size at every aligned offset, with a different value in each byte.
   Needs only lui, auipc, addi, slli, add and stores, and has no back-to-back dependencies.
   It does not read the data back: the testbench checks the bytes sent to memory. */
#include "riscv_test.h"

.macro gap
  nop
  nop
  nop
  nop
.endm

  .section .text.init
  .globl _start
_start:
  lui x1, 0x11223
  lui x2, 0x55667
  li x4, 1
1:
  auipc x5, %pcrel_hi(scratch)
2:
  auipc x6, %pcrel_hi(tohost)
  gap
  addi x1, x1, 0x344
  addi x2, x2, 0x788
  addi x5, x5, %pcrel_lo(1b)
  addi x6, x6, %pcrel_lo(2b)
  gap
  slli x1, x1, 32
  gap
  add x1, x1, x2
  gap

  sb x1, 0(x5)
  sb x1, 1(x5)
  sb x1, 2(x5)
  sb x1, 3(x5)
  sb x1, 4(x5)
  sb x1, 5(x5)
  sb x1, 6(x5)
  sb x1, 7(x5)

  sh x1, 8(x5)
  sh x1, 10(x5)
  sh x1, 12(x5)
  sh x1, 14(x5)

  sw x1, 16(x5)
  sw x1, 20(x5)

  sd x1, 24(x5)
  sd x1, -8(x5)

3:
  sw x4, 0(x6)
  gap
  j 3b

  .data
RVTEST_DATA_BEGIN
  .dword 0
scratch:
  .fill 4, 8, 0
RVTEST_DATA_END
