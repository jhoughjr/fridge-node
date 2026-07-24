// Owns the ESP-IDF httpd instance. Handlers are plain C (ESP-IDF's httpd
// callback signature/lifecycle is exactly the kind of thing this project
// keeps out of Swift — see the design note in main/CMakeLists.txt) and call
// straight into Swift for the actual response bodies.

#include "http_server.h"

#include <stdlib.h>
#include <string.h>

#include "esp_http_server.h"
#include "esp_log.h"

static const char *TAG = "fridge_http";

// Implemented in Swift (Main.swift). Returns a pointer to a statically
// allocated (strdup'd once, then cached forever) HTML buffer — never freed,
// never call free() on the result.
extern const char *fridge_dashboard_html(void);

// Implemented in Swift (Main.swift). Returns a freshly heap-allocated JSON
// C string (via strdup) on every call, or NULL on failure. Caller (this
// file) owns it and must free() it after use.
extern char *fridge_api_json(void);

static esp_err_t root_get_handler(httpd_req_t *req) {
    const char *html = fridge_dashboard_html();
    if (html == NULL) {
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }
    httpd_resp_set_type(req, "text/html");
    return httpd_resp_send(req, html, HTTPD_RESP_USE_STRLEN);
}

static esp_err_t api_json_get_handler(httpd_req_t *req) {
    char *json = fridge_api_json();
    if (json == NULL) {
        httpd_resp_send_500(req);
        return ESP_FAIL;
    }
    httpd_resp_set_type(req, "application/json");
    esp_err_t err = httpd_resp_send(req, json, HTTPD_RESP_USE_STRLEN);
    free(json);
    return err;
}

static const httpd_uri_t root_uri = {
    .uri = "/",
    .method = HTTP_GET,
    .handler = root_get_handler,
};

static const httpd_uri_t api_json_uri = {
    .uri = "/api.json",
    .method = HTTP_GET,
    .handler = api_json_get_handler,
};

esp_err_t fridge_http_start(void) {
    httpd_handle_t server = NULL;
    httpd_config_t config = HTTPD_DEFAULT_CONFIG();

    esp_err_t err = httpd_start(&server, &config);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "httpd_start failed: %s", esp_err_to_name(err));
        return err;
    }

    ESP_ERROR_CHECK(httpd_register_uri_handler(server, &root_uri));
    ESP_ERROR_CHECK(httpd_register_uri_handler(server, &api_json_uri));

    ESP_LOGI(TAG, "http server started on port %d", config.server_port);
    return ESP_OK;
}
