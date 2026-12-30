# IP OLED Framebuffer 512 byte trên FPGA Arty A7-35T

**VHDL · Vivado 2022.2 · Vitis 2022.2 · MicroBlaze · AXI4-Lite · OLED I2C**

## Tổng quan

IP `oledfb_ip` lưu ảnh đơn sắc **128 × 32 pixel** trong 512 byte. MicroBlaze ghi từng điểm theo tọa độ `(x, y)`, đọc lại dữ liệu qua AXI4-Lite rồi ghép tám điểm theo chiều dọc thành một byte để gửi qua I2C. Hệ thống sử dụng 32 hàng cuối của màn hình OLED 128 × 64.

[Báo cáo đầy đủ](DangVanHuy_TKHTN.pdf) · [Testbench](tb/tb_oledfb_ip.vhd) · [Kết nối phần cứng](sw/README.md) · [Báo cáo Vivado](soc/util_ip.rpt)

| Khối | Chức năng |
|---|---|
| [oledfb_ip_v1_0](rtl/oledfb_ip_v1_0.vhd) | Giao diện IP, bus dữ liệu 32 bit, địa chỉ 14 bit, cổng quét 9 bit |
| [oledfb_ip_v1_0_S00_AXI](rtl/oledfb_ip_v1_0_S00_AXI.vhd) | Xử lý năm kênh AXI4-Lite, giải mã tọa độ và lưu ảnh trong tám mảng RAM 512 × 1 bit |
| [MicroBlaze](sw/src/helloworld.c) | Kiểm tra bộ nhớ, tạo hình và truyền từng trang ra OLED |
| [AXI GPIO và UARTLite](docs/block_design.png) | Điều khiển SCL, SDA và gửi kết quả kiểm tra về máy tính |

Một pixel dùng bit 0 của một từ 32 bit tại địa chỉ `0x44A00000 + 4 × (128 × y + x)`. Vì mỗi từ cách nhau 4 byte, [Address Editor](docs/address_editor.png) cấp cửa sổ **16 KiB** cho 4.096 điểm. Bộ nhớ ảnh thực tế chỉ cần **4.096 bit**.

## Kiểm chứng và tài nguyên

Số liệu lấy từ [báo cáo tổng hợp riêng của IP](soc/util_ip.rpt) trên `xc7a35ticsg324-1L`.

| Khối | LUT | FF | Block RAM Tile | DSP |
|---|---:|---:|---:|---:|
| OLED Framebuffer | 318 | 31 | 0 | 0 |

Trong 318 LUT, 256 LUT làm RAM phân tán và 62 LUT thực hiện logic. Khi tích hợp hệ thống, Vivado có thể tối ưu phần logic của cổng quét chưa sử dụng.

| Hạng mục | Kết quả |
|---|---|
| Đọc ghi qua AXI4-Lite | PASS, 14 mẫu × 4.096 pixel = 57.344 lần so sánh |
| Kết nối I2C | Nhận ACK tại địa chỉ 7 bit `0x3C` |
| UART | 9.600 baud, thứ tự mẫu `0 → 1 → 2 → 0` |
| Hiển thị | 128 × 32 pixel tại các hàng 32–63 của OLED 128 × 64 |

## Mô phỏng

[Testbench VHDL](tb/tb_oledfb_ip.vhd) thay đổi thứ tự nhận địa chỉ và dữ liệu ghi, trì hoãn phản hồi, kiểm tra WSTRB, địa chỉ lệch, reset giữa giao dịch và 12 mẫu phụ thuộc địa chỉ.

![Dạng sóng ghi AXI4-Lite](docs/waveform.png)

*Hình 1. Giao dịch ghi trong XSim. BVALID được giữ ở mức cao trong khi chờ BREADY.*

## Thử nghiệm trên kit

### Kiểm tra framebuffer và giao tiếp I2C

Chương trình ghi toàn bộ ảnh theo từng mẫu rồi đọc lại từng điểm. Khi bộ đếm sai lệch bằng 0, chương trình in PASS, dò địa chỉ OLED và bắt đầu vòng lặp hiển thị.

![Kết quả kiểm thử bằng Vitis Serial Terminal](docs/serial_monitor.png)

*Hình 2. MicroBlaze đọc ghi thành công và nhận phản hồi từ OLED trên COM14.*

### Kết quả hiển thị trên OLED

| Mẫu 0 · Khung và đường chéo | Mẫu 1 · Bàn cờ | Mẫu 2 · Sọc dọc |
|:---:|:---:|:---:|
| ![Khung chữ nhật](docs/oled_khung.png) | ![Bàn cờ](docs/oled_ban_co.png) | ![Sọc dọc](docs/oled_soc_doc.png) |
| 376 điểm sáng | 2.048 điểm sáng | 1.024 điểm sáng |

*Hình 3. Ba ảnh chụp trên Arty A7-35T. Số điểm sáng được tính theo hàm vẽ. Chương trình chờ 3 giây trước mỗi lần đổi mẫu.*

Xem thêm [ảnh Vivado và ảnh thực nghiệm](docs/), [sơ đồ sau tổng hợp](docs/rtl_schematic.png) và [cấu hình IP](docs/ip_config.png).

## Hạn chế

- MicroBlaze cần đọc 4.096 điểm để ghép một khung. Cổng `scan_byte` chưa nối với bộ phát I2C phần cứng.
- I2C được điều khiển bằng phần mềm qua GPIO. Tần số SCL và tốc độ cập nhật tối đa chưa được đo.
- Bảng 19 trong báo cáo PDF trình bày tổng thời gian chờ theo mã I2C. Lệnh build bên dưới tạo báo cáo timing và công suất sau định tuyến tại `soc/build/timing.rpt` và `soc/build/power.rpt`.

## Cấu trúc mã nguồn

| Thư mục | Nội dung |
|---|---|
| [docs/](docs/) | Ảnh mô phỏng, cấu hình Vivado, Terminal và màn hình thực tế |
| [rtl/](rtl/) | Hai tệp VHDL, mô tả IP, giao diện tùy chỉnh và driver BSP |
| [sim/](sim/) | [Script chạy mô phỏng XSim](sim/run_xsim.bat) |
| [soc/](soc/) | Block Design, XDC, script tạo project, build và báo cáo tổng hợp IP |
| [sw/](sw/) | Mã C cho MicroBlaze, linker script, script Vitis và hướng dẫn đấu dây |
| [tb/](tb/) | Testbench VHDL tự kiểm tra |

## Hướng dẫn sử dụng

Dùng Vivado và Vitis 2022.2 trên Windows. Mở Command Prompt tại thư mục gốc của repo. Ví dụ bên dưới dùng thư mục cài đặt `D:\Xilinx`.

### 1. Chạy mô phỏng độc lập

```bat
call D:\Xilinx\Vivado\2022.2\settings64.bat
sim\run_xsim.bat
```

Để xem waveform trong Vivado, cài board files Arty A7-35T phiên bản 1.1, mở [MO_PROJECT.bat](soc/MO_PROJECT.bat) rồi chọn **Run Behavioral Simulation → Run All**. Chạy XSim bằng dòng lệnh ở trên chỉ cần RTL và testbench.

### 2. Tạo phần cứng

Đóng project đang mở trước khi chạy lệnh batch.

```bat
vivado -mode batch -source soc/build.tcl
```

[create_project.tcl](soc/create_project.tcl) sao chép Block Design gốc vào `soc/project/`, chuyển GPIO sang hai chân hai chiều và tạo wrapper. Luôn dùng script để tạo project lần đầu vì file BD gốc còn cấu hình 7 chân của phiên bản trước. Khi build thành công, `soc/build/` chứa bitstream, XSA và các báo cáo của phiên bản I2C.

### 3. Tạo ứng dụng và chạy trên kit

```bat
call D:\Xilinx\Vitis\2022.2\settings64.bat
xsct sw/build.tcl
```

Mở workspace `sw/workspace/` trong Vitis. Nạp bitstream vừa tạo và chạy ứng dụng `oledfb_ip`. Xem [sơ đồ nối dây và hướng dẫn chạy](sw/README.md).

**Báo cáo đầy đủ:** [DangVanHuy_TKHTN.pdf](DangVanHuy_TKHTN.pdf)
