/*
// =============================================================================
// This is link.ld copy from coremark.ld, The following is the statement.
// =============================================================================
//  Program : coremark.ld
//  Author  : Chun-Jen Tsai
//  Date    : Sep/24/2022
// -----------------------------------------------------------------------------
//  Revision information:
//
//  Dec/2026: link.ld, one linker script for all nine CoreMark-PRO workloads
//  (run rule 3: every workload linked with the same flags). It replaces
//  link-core.ld and link-cjpeg-rose7-preset.ld, which differed only in sizes.
//  Sized for the largest workload rather than per workload: 1 MB of code,
//  a 16 MB heap and a 64 KB stack, all in DDR. The heap and stack are NOBITS,
//  so they cost nothing in the ELF the UART boot loader has to transfer.
// -----------------------------------------------------------------------------
//  Description:
//  This is the linker script of the CoreMark benchmark for DDRx memory.
// -----------------------------------------------------------------------------
//  License information:
//
//  This software is released under the BSD-3-Clause Licence,
//  see https://opensource.org/licenses/BSD-3-Clause for details.
//  In the following license statements, "software" refers to the
//  "source code" of the complete hardware/software system.
//
//  Copyright 2019,
//                    Embedded Intelligent Systems Lab (EISL)
//                    Deparment of Computer Science
//                    National Chiao Tung Uniersity
//                    Hsinchu, Taiwan.
//
//  All rights reserved.
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  1. Redistributions of source code must retain the above copyright notice,
//     this list of conditions and the following disclaimer.
//
//  2. Redistributions in binary form must reproduce the above copyright notice,
//     this list of conditions and the following disclaimer in the documentation
//     and/or other materials provided with the distribution.
//
//  3. Neither the name of the copyright holder nor the names of its contributors
//     may be used to endorse or promote products derived from this software
//     without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
// =============================================================================
*/

__stack_size = 0x10000;
__heap_size  = 0x1000000;

MEMORY
{
    code_ram   (rx!rw) : ORIGIN = 0x80001000, LENGTH = 0x00100000 /*  1 MB */
    data_ram   (rw!x)  : ORIGIN = 0x80101000, LENGTH = 0x02000000 /* 32 MB */
}

ENTRY(crt0)

SECTIONS
{
    .text :
    {
        *(.text*)
    } > code_ram

    .data :
    {
		*(.rela.srodata)
        *(.rela.sdata)
        *(.data)
        *(.data*)
        *(.bss)
        *(.rodata*)
        *(.srodata*)
        *(.sdata*)
        *(.sbss*)
    } > data_ram

    .heap : ALIGN(0x10)
    {
        __heap_start = .;
        . += __heap_size;
    } > data_ram

    .stack : ALIGN(0x10)
    {
        . += __stack_size;
        __stack_top = .;
    } > data_ram
}

