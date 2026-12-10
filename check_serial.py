import time
import serial

ser = serial.Serial("/dev/ttyUSB0", 921600, timeout=2)
time.sleep(2)
ser.reset_input_buffer()
data = ser.read(40)
print(len(data), "bytes")
print(data.hex(" "))
ser.close()
