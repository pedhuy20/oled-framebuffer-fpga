/******************************************************************************
*
* Copyright (C) 2009 - 2014 Xilinx, Inc.  All rights reserved.
*
* Permission is hereby granted, free of charge, to any person obtaining a copy
* of this software and associated documentation files (the "Software"), to deal
* in the Software without restriction, including without limitation the rights
* to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
* copies of the Software, and to permit persons to whom the Software is
* furnished to do so, subject to the following conditions:
*
* The above copyright notice and this permission notice shall be included in
* all copies or substantial portions of the Software.
*
* Use of the Software is limited solely to applications:
* (a) running on a Xilinx device, or
* (b) that interact with a Xilinx device through a bus or interconnect.
*
* THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
* IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
* FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL
* XILINX  BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
* WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF
* OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
* SOFTWARE.
*
* Except as contained in this notice, the name of the Xilinx shall not be used
* in advertising or otherwise to promote the sale, use or other dealings in
* this Software without prior written authorization from Xilinx.
*
******************************************************************************/

/*
 * helloworld.c: simple test application
 *
 * This application configures UART 16550 to baud rate 9600.
 * PS7 UART (Zynq) is not initialized by this application, since
 * bootrom/bsp configures it to baud rate 115200
 *
 * ------------------------------------------------
 * | UART TYPE   BAUD RATE                        |
 * ------------------------------------------------
 *   uartns550   9600
 *   uartlite    Configurable only in HW design
 *   ps7_uart    115200 (configured by bootrom/bsp)
 */

#include "xparameters.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "platform.h"
#include "sleep.h"
#include "xil_types.h"

/* Select the controller here. Address ACK cannot identify the controller. */
#ifndef OLED_SH1106
#define OLED_SH1106 0
#endif
#if OLED_SH1106
#define COL_OFFSET 2U
#else
#define COL_OFFSET 0U
#endif

#define FB_BASE XPAR_OLEDFB_IP_0_S00_AXI_BASEADDR
#define GPIO_BASE XPAR_AXI_GPIO_0_BASEADDR
#define W 128U
#define H 32U
#define SCL 1U /* JA4, D12 */
#define SDA 2U /* JA2, B11 */
#define IDLE (SCL | SDA)
#define TRI (GPIO_BASE + 4U)
#define FIRST_PAGE 4U
#if (XPAR_OLEDFB_IP_0_S00_AXI_HIGHADDR - XPAR_OLEDFB_IP_0_S00_AXI_BASEADDR) < 16383
#error "Expected 16 KiB AXI pixel window"
#endif

static u8 address;
enum { OK, NACK, SCL_LOW, SDA_LOW, GPIO_CONFIG };

/* Open drain. DATA always zero. TRI=1 releases the wire to the pull-up. */
static void lines(u32 released)
{
    Xil_Out32(TRI, released);
    usleep(5);
}
static int raise_clock(u32 data)
{
    unsigned n;
    lines(SCL | data);
    for (n=0; n<1000; ++n) {
        if (Xil_In32(GPIO_BASE) & SCL) {
            usleep(5);
            return OK;
        }
        usleep(1);
    }
    lines(IDLE);
    return SCL_LOW;
}
static int bus_stop(void)
{
    lines(0);
    if (raise_clock(0)) return SCL_LOW;
    lines(IDLE);
    return (Xil_In32(GPIO_BASE) & SDA) ? OK : SDA_LOW;
}
static int bus_init(void)
{
    unsigned i;
    lines(IDLE);
    Xil_Out32(GPIO_BASE, 0U);
    if ((Xil_In32(TRI) & IDLE) != IDLE) return GPIO_CONFIG;
    if (raise_clock(SDA)) return SCL_LOW;
    if (Xil_In32(GPIO_BASE) & SDA) return OK;
    /* Slave may still be sending a byte after a MicroBlaze reset. */
    for (i=0; i<9; ++i) {
        lines(SDA);
        if (raise_clock(SDA)) return SCL_LOW;
        if (Xil_In32(GPIO_BASE) & SDA) break;
    }
    lines(SDA);
    return bus_stop();
}
static int send_byte(u8 value)
{
    unsigned mask;
    int result;
    for (mask=128; mask; mask>>=1) {
        u32 data=(value & mask) ? SDA : 0;
        lines(data);
        if (raise_clock(data)) return SCL_LOW;
        lines(data);
    }
    lines(SDA);
    if (raise_clock(SDA)) return SCL_LOW;
    result=(Xil_In32(GPIO_BASE) & SDA) ? NACK : OK;
    lines(SDA);
    return result;
}
static int packet(int control, const u8 *bytes, unsigned count)
{
    unsigned i;
    int result, end;
    if (raise_clock(SDA)) return SCL_LOW;
    if (!(Xil_In32(GPIO_BASE) & SDA)) return SDA_LOW;
    lines(SCL); /* START */
    lines(0);
    result=send_byte((u8)(address<<1));
    if (!result && control>=0) result=send_byte((u8)control);
    for (i=0; !result && i<count; ++i) result=send_byte(bytes[i]);
    if (result==SCL_LOW) return result;
    end=bus_stop();
    return end ? end : result;
}
static int oled_init(void)
{
    static const u8 init[]={
        0xAE,0xD5,0x80,0xA8,0x3F,0xD3,0x00,0x40,
#if OLED_SH1106
        0xAD,0x8B,
#else
        0x8D,0x14,0x20,0x02, /* charge pump, page addressing */
#endif
        0xA1,0xC8,0xDA,0x12,0x81,0x7F,0xD9,0xF1,0xDB,0x40,0xA4,0xA6
    };
    int rc;
    usleep(100000);
    rc=bus_init();
    if (rc) return rc;
    address=0x3C;
    rc=packet(-1,0,0);
    if (rc==NACK) {
        address=0x3D;
        rc=packet(-1,0,0);
    }
    if (rc) return rc;
    xil_printf("I2C ACK 0x%x\r\n",(unsigned)address);
    return packet(0,init,sizeof init);
}
static void pixel_write(unsigned x, unsigned y, unsigned v)
{
    Xil_Out32(FB_BASE + 4U*(y*W+x), v & 1U);
}
static unsigned pixel_read(unsigned x, unsigned y)
{
    return Xil_In32(FB_BASE + 4U*(y*W+x)) & 1U;
}
static unsigned fb_test(void)
{
    unsigned x,y,p,errors=0;
    for (p=0; p<14; ++p) {
        for(y=0;y<H;++y) for(x=0;x<W;++x) {
            unsigned a=y*W+x;
            unsigned v=p<2?p:((a>>(p-2))&1U);
            pixel_write(x,y,v);
        }
        for(y=0;y<H;++y) for(x=0;x<W;++x) {
            unsigned a=y*W+x;
            unsigned v=p<2?p:((a>>(p-2))&1U);
            if(pixel_read(x,y)!=v) ++errors;
        }
    }
    return errors;
}
static void draw(unsigned mode)
{
    unsigned x,y,v;
    for(y=0;y<H;++y) for(x=0;x<W;++x) {
        if(mode==0) v=(x==0||x==127||y==0||y==31||x==4*y||x==127-4*y);
        else if(mode==1) v=((x/8+y/8)&1U);
        else v=(x%16<4);
        pixel_write(x,y,v);
    }
}
/* Read the IP directly. A single 128-byte transfer buffer is reused.
 * Blank pages 0..3 once. Refresh only pages 4..7 thereafter. */
static int flush(int first)
{
    unsigned page,x,b;
    u8 row[W];
    for (page=0;page<8;++page) {
        u8 pos[]={ (u8)(0xB0U+page), COL_OFFSET, 0x10 };
        int active=(page>=FIRST_PAGE && page<FIRST_PAGE+H/8);
        int rc;
        if (!first && !active) continue;
        for (x=0;x<W;++x) {
            row[x]=0;
            if (active) for (b=0;b<8;++b)
                row[x]|=(u8)(pixel_read(x,(page-FIRST_PAGE)*8+b)<<b);
        }
        rc=packet(0,pos,sizeof pos);
        if (rc) return rc;
        rc=packet(0x40,row,W);
        if (rc) return rc;
    }
    return OK;
}
int main(void)
{
    unsigned errors,mode=0;
    init_platform();
    xil_printf("\r\nOLED framebuffer test\r\n");
    xil_printf("FB base: %08x\r\n", (unsigned)FB_BASE);
    errors=fb_test();
    xil_printf("Pixel tests: 14 x 4096\r\n");
    if(errors) {
        xil_printf("FAIL: %d mismatches\r\n",errors);
        while(1) { }
    }
    xil_printf("PASS: AXI framebuffer read/write\r\n");
    xil_printf("128x32 / 512 B -> 128x64 I2C, %s\r\n",
               OLED_SH1106 ? "SH1106" : "SSD1306");
    for (;;) {
        const u8 on=0xAF;
        int rc=oled_init();
        if (!rc) {
            draw(mode);
            rc=flush(1);
            if (!rc) rc=packet(0,&on,1);
        }
        while (!rc) {
            xil_printf("OLED pattern %d\r\n",mode);
            sleep(3);
            mode=(mode+1)%3;
            draw(mode);
            rc=flush(0);
        }
        if (rc==GPIO_CONFIG) xil_printf("Check 2-bit bidirectional GPIO / new bitstream");
        else if (rc==SCL_LOW) xil_printf("SCL stuck LOW (JA4)");
        else if (rc==SDA_LOW) xil_printf("SDA stuck LOW (JA2)");
        else xil_printf("I2C NACK: check 0x3C/0x3D, wiring and power");
        xil_printf(" - retry in 2 s\r\n");
        sleep(2);
    }
}
