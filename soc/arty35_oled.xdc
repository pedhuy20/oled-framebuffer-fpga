## Arty A7-35T, Pmod JA. Pull both lines up externally to 3.3 V.
## I2C SCL (JA4)
set_property -dict {PACKAGE_PIN D12 IOSTANDARD LVCMOS33} [get_ports {oled_gpio_tri_io[0]}]
## I2C SDA (JA2)
set_property -dict {PACKAGE_PIN B11 IOSTANDARD LVCMOS33} [get_ports {oled_gpio_tri_io[1]}]
