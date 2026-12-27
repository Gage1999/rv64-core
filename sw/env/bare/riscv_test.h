/* riscv-tests environment for a core without CSRs or traps.
   Results are stored to tohost directly instead of going through ecall. */
#ifndef BARE_RISCV_TEST_H
#define BARE_RISCV_TEST_H

#define TESTNUM gp

#define RVTEST_RV64U \
  .macro init;       \
  .endm

#define RVTEST_CODE_BEGIN                                                  \
  .section .text.init;                                                     \
  .globl _start;                                                           \
  _start:                                                                  \
  .irp r, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18,   \
          19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31;              \
  li x\r, 0;                                                               \
  .endr;                                                                   \
  init

#define RVTEST_CODE_END \
  write_tohost:         \
  sw TESTNUM, tohost, t5; \
  j write_tohost;       \
  unimp

#define RVTEST_PASS \
  fence;            \
  li TESTNUM, 1;    \
  j write_tohost

#define RVTEST_FAIL        \
  fence;                   \
  1: beqz TESTNUM, 1b;     \
  sll TESTNUM, TESTNUM, 1; \
  or TESTNUM, TESTNUM, 1;  \
  j write_tohost

#define RVTEST_DATA_BEGIN                                            \
  .pushsection .tohost, "aw", @progbits;                             \
  .align 6; .global tohost; tohost: .dword 0; .size tohost, 8;       \
  .align 6; .global fromhost; fromhost: .dword 0; .size fromhost, 8; \
  .popsection;                                                       \
  .align 4

#define RVTEST_DATA_END .align 4

#endif
