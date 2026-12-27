/* Pipeline hazards in one short program: forwarding distance 1 to 3, load-use,
   store data forwarding, and wrong-path instructions after taken branches. */
#include "riscv_test.h"
#include "test_macros.h"

RVTEST_RV64U
RVTEST_CODE_BEGIN

  la x20, scratch

test_2:
  li TESTNUM, 2
  li x1, 1
  add x2, x1, x1
  add x3, x2, x1
  add x4, x3, x1
  li x5, 4
  bne x4, x5, fail

test_3:
  li TESTNUM, 3
  li x1, 0x55
  sd x1, 0(x20)
  ld x2, 0(x20)
  addi x3, x2, 1
  li x4, 0x56
  bne x3, x4, fail

test_4:
  li TESTNUM, 4
  ld x2, 0(x20)
  sd x2, 8(x20)
  ld x3, 8(x20)
  bne x2, x3, fail

test_5:
  li TESTNUM, 5
  li x1, 0
  beq x0, x0, 1f
  addi x1, x1, 1
  addi x1, x1, 2
  addi x1, x1, 4
  sd x0, 0(x20)
1:
  bnez x1, fail
  ld x2, 0(x20)
  li x3, 0x55
  bne x2, x3, fail

test_6:
  li TESTNUM, 6
  li x1, 5
  li x2, 0
1:
  add x2, x2, x1
  addi x1, x1, -1
  bnez x1, 1b
  li x3, 15
  bne x2, x3, fail

test_7:
  li TESTNUM, 7
  addi x0, x0, 7
  add x1, x0, x0
  bnez x1, fail

  TEST_PASSFAIL

RVTEST_CODE_END

  .data
RVTEST_DATA_BEGIN
  .align 3
scratch:
  .dword 0
  .dword 0
RVTEST_DATA_END
