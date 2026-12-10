
/* Copyright Massachusetts Institute of Technology 1990,1991 */

#ifndef lint
static char rcsid[] = "$Header: random.c,v 1.3 91/07/18 14:36:18 root Exp $";
#endif
/* $Log:	random.c,v $
 * Revision 1.3  91/07/18  14:36:18  root
 * fixed constants to match original
 * 
 * Revision 1.2  91/06/06  13:56:23  dcurtis
 * added copyright notice
 * 
 * Revision 1.1  91/02/04  23:21:39  mtv
 * Initial revision
 * 
 */

/*						*/
/*						*/
/*		IMPLEMENTATION OF		*/
/*			random			*/
/*						*/

#include "pclu_err.h"
#include "pclu_sys.h"
#include <stdint.h>

extern CLUREF clu_empty_string;
extern char **environ;

/*
 * The generator state is two 32-bit words and the sequence is defined in
 * terms of 32-bit arithmetic.  CLUREF.num is a 64-bit long on LP64 hosts, so
 * the state is kept in explicit uint32_t and every step is done in 32 bits;
 * this reproduces the original 32-bit sequences exactly.
 */
static uint32_t random_hi;
static uint32_t random_lo;
static int random_init = 0;

#define hi random_hi
#define lo random_lo
#define init random_init

#define RANDOM_HI0 0xbfc896dfU
#define RANDOM_LO0 0x6ab8724aU

errcode randomOPreset()
{
	hi = RANDOM_HI0;
	lo = RANDOM_LO0;
	init = true;
	signal(ERR_ok);
	}

errcode randomOPseed(x)
CLUREF x;
{
	if (init == false) {
		hi = RANDOM_HI0;
		lo = RANDOM_LO0;
		init = true;
		}
	hi = hi ^ (uint32_t)x.num;
	signal(ERR_ok);
	}

errcode randomOPnext(x, ans)
CLUREF x, *ans;
{
uint32_t n1, n0, save;
uint32_t flag;
int32_t shifted;

	if (init == false) {
		hi = RANDOM_HI0;
		lo = RANDOM_LO0;
		init = true;
		}
	n1 = hi;
	n0 = lo;
	lo = n1;
	flag = n1 & 1;
	n0 = (n0 >> 1) | (flag << 31);
	save = n1 ^ n0;
	hi = save;
	/* arithmetic shift of the signed 32-bit value, then force non-negative */
	shifted = ((int32_t)save) >> 2;
	ans->num = (long)((uint32_t)shifted & 0x7fffffffU) % x.num;
	signal(ERR_ok);
	}
