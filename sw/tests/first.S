/* First program to bring up: independent addi instructions, then a store to tohost.
   Needs only lui, addi, slli, sw and jal, and has no back-to-back dependencies. */
#include "riscv_test.h"

  .section .text.init
  .globl _start
_start:
  li x1, 1
  li x2, 2
  li x3, 3
  li x4, 1
  lui x5, %hi(tohost_offset)
  li x6, 1
  li x7, 7
  li x8, 8
  li x9, 9
  slli x6, x6, 31
  nop
  nop
  nop
  nop
  add x5, x5, x6
  nop
  nop
  nop
  nop
1:
  sw x4, 0(x5)
  nop
  nop
  nop
  nop
  j 1b

  .equ tohost_offset, 0x1000

RVTEST_DATA_BEGIN
RVTEST_DATA_END
