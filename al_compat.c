/*
 * al_compat.c - C library functions that upstream benchmark sources call by their
 * standard name but that elibc does not provide. Archived into libelibc.a with the rest
 * of the C library, so the linker pulls it into a workload only if that workload calls
 * one of these.
 *
 * The benchmark sources themselves stay unmodified (coremarkpro.md5).
 */
#include <stddef.h>

typedef void ee_FILE;
extern int th_fclose(ee_FILE *fp);

/* zip-test: zip_darkmark.c:170 closes its input with fclose() where every other call
 * there goes through th_* (th_fopen, th_fread). Route it the same way. Reached only
 * when a file name is given on the command line, which never happens on this board. */
int fclose(ee_FILE *fp) { return th_fclose(fp); }
