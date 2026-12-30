/* Branch and jump hazards that the rv64ui programs do not cover, such as wrong-path
   stores after a taken branch. Each case has its own test number. */
#include "riscv_test.h"
#include "test_macros.h"

RVTEST_RV64U
RVTEST_CODE_BEGIN

  la x20, scratch

test_1:
  li TESTNUM, 1
  li x1, 1
  sd x1, 0(x20)
  sd x1, 8(x20)
  sd x1, 16(x20)
  add x2, x1, 1
  add x4, x1, 2
  add x5, x1, 4
  beq x0, x0, 1f
  sd x2, 0(x20)
  sd x4, 8(x20)
  sd x5, 16(x20)
1:
  ld x2, 0(x20)
  ld x4, 8(x20)
  ld x5, 16(x20)
  li x6, 1
  bne x2, x6, fail
  bne x4, x6, fail
  bne x5, x6, fail

test_2:
  li TESTNUM, 2
  li x1, 1
  li x2, 2
  sd x0, 0(x20)
  sd x1, 0(x20)
  beq x0, x0, 1f
  ld x2, 0(x20)
1:
  add x4, x2, x1
  li x5, 3
  bne x4, x5, fail

test_3:
  li TESTNUM, 3
  li x1, 4
  li x4, 5
  sd x1, 0(x20)
  ld x2, 0(x20)
  beq x2, x1, 1f
  add x2, x4, x1
1:
  add x5, x4, x0
  ld x5, 0(x20)
  beq x5, x4, 2f
  add x6, x4, x1
2:
  li x5, 9
  bne x6, x5, fail
  bne x2, x1, fail

test_4:
  li TESTNUM, 4
  la x1, target_4
  li x4, 1
  sd x1, 0(x20)
  ld x2, 0(x20)
  jalr x6, x2, 0
  addi x4, x4, 1
target_4:
  li x5, 1
  bne x4, x5, fail

test_5:
  li TESTNUM, 5
  li x4, 2
  li x5, 3
  li x6, 0
  la x1, target_5
  jalr x2, x1, 5
target_5:
  add x6, x4, x5
  bnez x6, fail

test_6:
  li TESTNUM, 6
  la x6, target_6
  li x1, 1
  li x2, 2
  li x5, 3
  sd x1, 0(x20)
  sd x2, 8(x20)
  jalr x4, x6, 0
  sd x5, 0(x20)
target_6:
  jal x0, target_6_1
  sd x5, 8(x20)
target_6_1:
  ld x5, 0(x20)
  bne x1, x5, fail
  ld x5, 8(x20)
  bne x2, x5, fail

test_7:
  li TESTNUM, 7
  li x5, 1
  li x6, 1
  li x7, 2
  jal x1, f
  addi x5, x5, 1
  jal x1, f
  addi x6, x6, 1
  beq x0, x0, 1f
f:
  ret
1:
  bne x5, x7, fail
  bne x6, x7 ,fail

test_8:
  li TESTNUM, 8
  li x4, 1
  li x5, 1
  la x1, target_8 + 1
  jalr x2, x1, -1
  addi x4, x5, 1
target_8:
  bne x4, x5, fail

  TEST_PASSFAIL

RVTEST_CODE_END

  .data
RVTEST_DATA_BEGIN
  .align 3
scratch:
  .dword 0
  .dword 0
  .dword 0
RVTEST_DATA_END
