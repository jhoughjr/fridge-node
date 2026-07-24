#ifndef FRIDGE_HTTP_SERVER_H
#define FRIDGE_HTTP_SERVER_H

#include "esp_err.h"

#ifdef __cplusplus
extern "C" {
#endif

// Starts the ESP-IDF httpd instance and registers GET / (dashboard HTML)
// and GET /api.json (current reading + history as JSON). Call once, after
// WiFi is up. The httpd's worker task(s) call back into Swift via
// fridge_dashboard_html() / fridge_api_json() (declared/implemented in
// Main.swift, see BridgingHeader.h) for the actual response bodies.
esp_err_t fridge_http_start(void);

#ifdef __cplusplus
}
#endif

#endif // FRIDGE_HTTP_SERVER_H
