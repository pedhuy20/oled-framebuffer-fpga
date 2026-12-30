----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 12/25/2026 03:42:04 PM
-- Design Name: 
-- Module Name: tb_oledfb_ip - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

use std.env.all;

entity tb_oledfb_ip is
--  Port ( );
end tb_oledfb_ip;

architecture Behavioral of tb_oledfb_ip is
  signal clk,resetn,av,ar,wv,wr,bv,br,arv,arr,rv,rr : std_logic := '0';
  signal a,ra : std_logic_vector(13 downto 0) := (others=>'0');
  signal strb : std_logic_vector(3 downto 0) := "0001";
  signal wd,rd : std_logic_vector(31 downto 0) := (others=>'0');
  signal b,r : std_logic_vector(1 downto 0);
  signal scan : std_logic_vector(8 downto 0) := (others=>'0');
  signal octet : std_logic_vector(7 downto 0);
begin
  clk <= not clk after 5 ns;
  -- Instantiate the RTL directly so XSim can run without the IP Catalog.
  dut: entity work.oledfb_ip_v1_0
    port map (
      scan_addr => scan, scan_byte => octet,
      s00_axi_aclk => clk, s00_axi_aresetn => resetn,
      s00_axi_awaddr => a, s00_axi_awprot => "000",
      s00_axi_awvalid => av, s00_axi_awready => ar,
      s00_axi_wdata => wd, s00_axi_wstrb => strb,
      s00_axi_wvalid => wv, s00_axi_wready => wr,
      s00_axi_bresp => b, s00_axi_bvalid => bv, s00_axi_bready => br,
      s00_axi_araddr => ra, s00_axi_arprot => "000",
      s00_axi_arvalid => arv, s00_axi_arready => arr,
      s00_axi_rdata => rd, s00_axi_rresp => r,
      s00_axi_rvalid => rv, s00_axi_rready => rr
    );
  process
    procedure tick is begin wait until rising_edge(clk); end;
    procedure write_at(n,value : natural; skew : natural:=0;
                       lanes : std_logic_vector(3 downto 0):="0001") is
      variable resp : std_logic_vector(1 downto 0):="00";
    begin
      if n mod 4/=0 then resp:="10"; end if;
      a<=std_logic_vector(to_unsigned(n,14)); wd<=std_logic_vector(to_unsigned(value,32));
      strb<=lanes;
      if skew=1 then
        av<='1'; tick; assert ar='1' severity failure; av<='0'; tick; tick;
        wv<='1'; tick; assert wr='1' severity failure; wv<='0';
      elsif skew=2 then
        wv<='1'; tick; assert wr='1' severity failure; wv<='0'; tick; tick;
        av<='1'; tick; assert ar='1' severity failure; av<='0';
      else av<='1'; wv<='1'; tick; assert ar='1' and wr='1' severity failure;
        av<='0'; wv<='0'; end if;
      -- Change released input channels; DUT must use captured payloads.
      a<=(others=>'1'); wd<=(others=>'1'); strb<="0000";
      loop tick; exit when bv='1'; end loop;
      tick; assert bv='1' and b=resp report "B response lost or incorrect" severity failure;
      br<='1'; tick; br<='0';
    end;
    procedure read_at(n,value : natural) is
      variable resp : std_logic_vector(1 downto 0):="00";
    begin
      if n mod 4/=0 then resp:="10"; end if;
      ra<=std_logic_vector(to_unsigned(n,14)); arv<='1'; tick;
      assert arr='1' severity failure; arv<='0'; ra<=(others=>'1');
      loop tick; exit when rv='1'; end loop;
      tick; assert rv='1' and r=resp and unsigned(rd)=value
        report "R mismatch at byte offset "&integer'image(n) severity failure;
      rr<='1'; tick; rr<='0';
    end;
  begin
    tick; tick; resetn<='1'; tick;
    for i in 0 to 4095 loop write_at(4*i,0,i mod 3); end loop;
    write_at(0,1); write_at(4*7*128,1); write_at(4*8*128,1);
    write_at(16380,1); scan<=(others=>'0'); wait for 1 ns;
    assert octet=x"81" severity failure;
    scan<=std_logic_vector(to_unsigned(128,9)); wait for 1 ns; assert octet=x"01" severity failure;
    scan<=(others=>'1'); wait for 1 ns; assert octet=x"80" severity failure;
    write_at(0,0,1,"1110"); read_at(0,1);
    write_at(1,0); read_at(1,0); read_at(0,1);
    write_at(0,0); read_at(0,0); read_at(4*7*128,1);
    -- Abort a half-write by reset; no stale AW may pair with the next W.
    a<=(others=>'0'); av<='1'; tick; av<='0'; resetn<='0'; tick; resetn<='1'; tick;
    write_at(4,1,2); read_at(0,0); read_at(4,1);
    for k in 0 to 11 loop
      for i in 0 to 4095 loop write_at(4*i,(i/(2**k)) mod 2,i mod 3); end loop;
      for i in 4095 downto 0 loop read_at(4*i,(i/(2**k)) mod 2); end loop;
    end loop;
    report "PASS AXI: 12 address signatures x 4096 pixels; AW/W skew, stalls, strobes, alignment, reset, page layout";
    finish; wait;
  end process;
  process begin wait for 15 ms; assert false report "AXI timeout" severity failure; wait; end process;
end Behavioral;
