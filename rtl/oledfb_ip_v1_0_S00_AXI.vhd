library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity oledfb_ip_v1_0_S00_AXI is
	generic (
		-- Users to add parameters here

		-- User parameters ends
		-- Do not modify the parameters beyond this line

		-- Width of S_AXI data bus
		C_S_AXI_DATA_WIDTH	: integer	:= 32;
		-- Width of S_AXI address bus
		C_S_AXI_ADDR_WIDTH	: integer	:= 14
	);
	port (
		-- Users to add ports here
        -- Frame buffer scan interface (512 bytes)
        scan_addr : in std_logic_vector(8 downto 0);
        scan_byte : out std_logic_vector(7 downto 0);

		-- User ports ends
		-- Do not modify the ports beyond this line

		-- Global Clock Signal
		S_AXI_ACLK	: in std_logic;
		-- Global Reset Signal. This Signal is Active LOW
		S_AXI_ARESETN	: in std_logic;
		-- Write address (issued by master, acceped by Slave)
		S_AXI_AWADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		-- Write channel Protection type. This signal indicates the
    		-- privilege and security level of the transaction, and whether
    		-- the transaction is a data access or an instruction access.
		S_AXI_AWPROT	: in std_logic_vector(2 downto 0);
		-- Write address valid. This signal indicates that the master signaling
    		-- valid write address and control information.
		S_AXI_AWVALID	: in std_logic;
		-- Write address ready. This signal indicates that the slave is ready
    		-- to accept an address and associated control signals.
		S_AXI_AWREADY	: out std_logic;
		-- Write data (issued by master, acceped by Slave) 
		S_AXI_WDATA	: in std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		-- Write strobes. This signal indicates which byte lanes hold
    		-- valid data. There is one write strobe bit for each eight
    		-- bits of the write data bus.    
		S_AXI_WSTRB	: in std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
		-- Write valid. This signal indicates that valid write
    		-- data and strobes are available.
		S_AXI_WVALID	: in std_logic;
		-- Write ready. This signal indicates that the slave
    		-- can accept the write data.
		S_AXI_WREADY	: out std_logic;
		-- Write response. This signal indicates the status
    		-- of the write transaction.
		S_AXI_BRESP	: out std_logic_vector(1 downto 0);
		-- Write response valid. This signal indicates that the channel
    		-- is signaling a valid write response.
		S_AXI_BVALID	: out std_logic;
		-- Response ready. This signal indicates that the master
    		-- can accept a write response.
		S_AXI_BREADY	: in std_logic;
		-- Read address (issued by master, acceped by Slave)
		S_AXI_ARADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		-- Protection type. This signal indicates the privilege
    		-- and security level of the transaction, and whether the
    		-- transaction is a data access or an instruction access.
		S_AXI_ARPROT	: in std_logic_vector(2 downto 0);
		-- Read address valid. This signal indicates that the channel
    		-- is signaling valid read address and control information.
		S_AXI_ARVALID	: in std_logic;
		-- Read address ready. This signal indicates that the slave is
    		-- ready to accept an address and associated control signals.
		S_AXI_ARREADY	: out std_logic;
		-- Read data (issued by slave)
		S_AXI_RDATA	: out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		-- Read response. This signal indicates the status of the
    		-- read transfer.
		S_AXI_RRESP	: out std_logic_vector(1 downto 0);
		-- Read valid. This signal indicates that the channel is
    		-- signaling the required read data.
		S_AXI_RVALID	: out std_logic;
		-- Read ready. This signal indicates that the master can
    		-- accept the read data and response information.
		S_AXI_RREADY	: in std_logic
	);
end oledfb_ip_v1_0_S00_AXI;

architecture arch_imp of oledfb_ip_v1_0_S00_AXI is
  -- AXI4LITE signals: independent address/data handshakes
  signal accept_aw, accept_w, accept_ar : std_logic;
  signal have_a, have_w, bv, rv : std_logic := '0';
  signal addr : std_logic_vector(13 downto 0) := (others=>'0');
  signal bit_value, lane_enabled : std_logic := '0';
  signal rd_byte : std_logic_vector(7 downto 0);
  -- Address decoding for reading and writing pixels
  -- Page = address(13:12), pixel bit = address(11:9), X = address(8:2).
  function byte_index(a : std_logic_vector(13 downto 0)) return natural is
    variable n : unsigned(8 downto 0);
  begin
    n := unsigned(a(13 downto 12) & a(8 downto 2));
    return to_integer(n);
  end;
begin
  assert C_S_AXI_DATA_WIDTH = 32 and C_S_AXI_ADDR_WIDTH = 14
    report "OLED framebuffer requires 32-bit data and 14-bit address" severity failure;
  -- I/O Connections assignments
  -- Implement axi_awready generation: accept address independently of data.
  accept_aw <= s_axi_aresetn and not have_a and not bv;
  -- Implement axi_wready generation
  accept_w <= s_axi_aresetn and not have_w and not bv;
  -- Implement axi_arready generation: no new read while response pending.
  accept_ar <= s_axi_aresetn and not rv;
  s_axi_awready <= accept_aw; s_axi_wready <= accept_w; s_axi_arready <= accept_ar;
  s_axi_bvalid <= bv;
  s_axi_rvalid <= rv;

  -- Implement memory mapped pixel select and write logic generation
  -- Eight 512-bit RAM planes; reset does not clear pixel memory.
  planes: for b in 0 to 7 generate
    type bit_ram is array (0 to 511) of std_logic;
    signal ram : bit_ram;
  begin
    -- Add user logic here: asynchronous scan output and AXI read byte
    scan_byte(b) <= ram(to_integer(unsigned(scan_addr)));
    rd_byte(b) <= ram(byte_index(s_axi_araddr));
    process(s_axi_aclk)
    begin
      if rising_edge(s_axi_aclk) then
        if s_axi_aresetn='1' and have_a='1' and have_w='1'
           and addr(1 downto 0)="00" and lane_enabled='1'
           and unsigned(addr(11 downto 9))=b then
          ram(byte_index(addr)) <= bit_value;
        end if;
      end if;
    end process;
  end generate;

  process(s_axi_aclk)
  begin
    if rising_edge(s_axi_aclk) then
      if s_axi_aresetn='0' then
        have_a <= '0'; have_w <= '0'; bv <= '0'; rv <= '0';
        s_axi_rdata <= (others=>'0'); s_axi_rresp <= "00"; s_axi_bresp <= "00";
      else
        -- Implement axi_awaddr latching
        if s_axi_awvalid='1' and accept_aw='1' then
          addr <= s_axi_awaddr; have_a <= '1';
        end if;
        -- Latch write data and byte enable independently
        if s_axi_wvalid='1' and accept_w='1' then
          bit_value <= s_axi_wdata(0); lane_enabled <= s_axi_wstrb(0); have_w <= '1';
        end if;
        -- Implement write response logic generation
        if have_a='1' and have_w='1' then
          have_a <= '0'; have_w <= '0'; bv <= '1'; s_axi_bresp <= "00";
          if addr(1 downto 0)/="00" then s_axi_bresp <= "10"; end if;
        elsif bv='1' and s_axi_bready='1' then bv <= '0';
        end if;
        -- Implement memory mapped pixel select and read logic generation
        -- Output register or memory read data; hold until RREADY.
        if s_axi_arvalid='1' and accept_ar='1' then
          rv <= '1'; s_axi_rdata <= (others=>'0'); s_axi_rresp <= "00";
          if s_axi_araddr(1 downto 0)="00" then
            s_axi_rdata(0) <= rd_byte(to_integer(unsigned(s_axi_araddr(11 downto 9))));
          else s_axi_rresp <= "10";
          end if;
        elsif rv='1' and s_axi_rready='1' then rv <= '0';
        end if;
      end if;
    end if;
  end process;
  -- User logic ends
end arch_imp;
