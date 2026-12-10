#define RX_PIN 16   // from the FPGA tx pin
#define TX_PIN 17   // unused, but must be a valid pin

void setup() {
  Serial.begin(921600);                          // USB side, to the laptop
  Serial2.setRxBufferSize(4096);                 // must come before begin()
  Serial2.begin(460800, SERIAL_8N1, RX_PIN, TX_PIN);  // FPGA side
}

void loop() {
  int n = Serial2.available();
  if (n > 0) {
    uint8_t buf[256];
    n = Serial2.readBytes(buf, min(n, 256));
    Serial.write(buf, n);
  }
}