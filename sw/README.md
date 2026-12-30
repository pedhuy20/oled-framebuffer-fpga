# Kết nối và chạy chương trình trên Arty A7-35T

[Trang chính](../README.md) · [Ràng buộc chân](../soc/arty35_oled.xdc) · [Chương trình C](src/helloworld.c)

## Đấu nối

Ngắt nguồn trước khi nối module OLED I2C 128 × 64 hỗ trợ 3,3 V. Đọc tên chân in trên module và đối chiếu số chân JA trên bo.

| OLED | Arty A7-35T | FPGA | AXI GPIO |
|---|---|---|---|
| SCL | JA4 | D12 | Bit 0 |
| SDA | JA2 | B11 | Bit 1 |
| GND | JA5 | GND | — |
| VCC | JA6 | 3,3 V | — |

SDA và SCL cần điện trở kéo lên 3,3 V. Nếu module chưa có, có thể dùng một điện trở 4,7 kΩ trên mỗi đường khi dùng dây ngắn. Không kéo tín hiệu lên 5 V.

## Thiết lập Vitis 2022.2

1. Chạy các lệnh build trong [README](../README.md). Script [build.tcl](build.tcl) tạo workspace mới từ `soc/build/design_1_oledfb_wrapper.xsa`. Bitstream và XSA phải thuộc cùng lần build.
2. Mở Vitis với `sw/workspace/`. Nếu dùng giao diện để tạo thủ công, chọn platform từ XSA mới, CPU `microblaze_0`, hệ điều hành standalone và Empty Application (C). Chép tệp trong [src](src/) vào thư mục nguồn của app, giữ một hàm main.
3. Chọn Program FPGA với `soc/build/design_1_oledfb_wrapper.bit`. Mở Serial Terminal trên COM của bo ở 9600 baud, 8N1, không dùng flow control.
4. Chọn ứng dụng `oledfb_ip` và chạy **Run As → Launch on Hardware (Single Application)**.

XSCT sao chép tệp nguồn vào workspace khi tạo ứng dụng lần đầu. Nếu đã có workspace, cập nhật các tệp đã sửa trong thư mục src của ứng dụng rồi Build Project. Khi thay đổi phần cứng, cập nhật hardware specification trước khi build lại platform.

## Cấu hình chương trình

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| `W`, `H` | 128, 32 | Kích thước vùng ảnh logic |
| `FIRST_PAGE` | 4 | Dùng trang 4–7, tương ứng 32 hàng cuối |
| `OLED_SH1106` | 0 | Dùng cấu hình SSD1306. Giá trị 1 chọn nhánh SH1106, độ lệch cột 2 |

Chương trình thử địa chỉ 0x3C và 0x3D. ACK chỉ cho biết thiết bị trả lời ở địa chỉ đó. Ảnh thực nghiệm trong repo dùng nhánh SSD1306. Chức năng kiểm tra bộ nhớ nằm trong `fb_test()` của ứng dụng. Hàm tự kiểm tra thanh ghi mẫu do IP Packager sinh không phù hợp với cách lưu một bit tại mỗi địa chỉ của IP này.

## Đọc kết quả

| Hiện tượng | Kiểm tra |
|---|---|
| Terminal trống | Kiểm tra COM, 9600 baud, stdout của BSP và ứng dụng ELF đã chạy |
| FAIL trước I2C | Đối chiếu base address framebuffer 0x44A00000 và XSA |
| SCL hoặc SDA stuck LOW | Ngắt nguồn, kiểm tra chân JA, GND và điện trở kéo lên |
| I2C NACK | Kiểm tra VCC, SCL, SDA và địa chỉ module |
| ACK nhưng hiển thị lệch | Xác định IC điều khiển, độ lệch cột và FIRST_PAGE |

[Ảnh kết quả trên Terminal](../docs/serial_monitor.png) · [Ảnh đấu nối và hiển thị](../docs/oled_khung.png)
