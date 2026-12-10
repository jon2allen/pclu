/* CLU wrapper for sin(x: real) returns (real) */

#include "pclu_err.h"
#include "pclu_sys.h"

errcode sin(CLUREF x, CLUREF *ret_1)
{
    ret_1->real = (float)__builtin_sin((double)x.real);
    signal(ERR_ok);
}
