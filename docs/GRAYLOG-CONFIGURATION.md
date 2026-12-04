# Graylog UI configuration walkthrough

Docker Compose starts Graylog, MongoDB, OpenSearch and the demo log shipper. Inputs, streams, dashboards, event definitions and notifications are configured in Graylog itself.

## 1. Sign in

Browse to `http://LINUX_SERVER_IP:9000/` (or the hostname entered in `.env`). Sign in with username `admin` and the password used in `scripts/init-linux.sh`.

## 2. Create the inputs

Open **System → Inputs**.

### Beats input for Filebeat

- Select **Beats** and choose **Launch new input**.
- Select the Graylog node.
- Title: `filebeat-beats`
- Bind address: `0.0.0.0`
- Port: `5044`
- Launch the input.

### Syslog UDP input for network devices

- Select **Syslog UDP** and choose **Launch new input**.
- Title: `network-syslog-udp`
- Bind address: `0.0.0.0`
- Port: `5140`
- Launch the input.

Optional: create a separate **Syslog TCP** input on TCP/5140, title `network-syslog-tcp`. TCP and UDP can use the same numeric port because they are different transports.

The demo Filebeat container continuously retries its Beats connection. The synthetic generator sends a UDP Syslog event every few seconds.

## 3. Verify incoming messages

Go to **Search**, select **Last 5 minutes**, and search `*`.

Useful queries after fields have arrived:

```text
is_demo:true
log_level:error
http_status_code:[500 TO 599]
source:edge-fw-01
message:"synthetic_network_event"
```

A Syslog message's `source` value depends on the device's hostname and Graylog parsing. Inspect the raw message and fields before relying on exact field names.

## 4. Create streams

Create and start these streams:

1. **Application Logs** — rule: `is_demo` matches `true` (or use `log_source_type` for real Filebeat sources).
2. **Network Device Logs** — rule: `message` contains `network-device`, or a source-host rule matching your actual Syslog sender field.

Make sure the stream is started. If a field does not appear in the rule selector, first verify the field exists in a received message.

## 5. Create an Infrastructure Operations dashboard

Create a dashboard called **Infrastructure Operations** and add widgets such as:

| Widget | Query / field |
|---|---|
| Incoming events | `*` — message count over time |
| Application errors | `log_level:error` — message count |
| HTTP 5xx responses | `http_status_code:[500 TO 599]` — message count |
| Top application services | Terms aggregation on `service_name` |
| Network events | `message:"synthetic_network_event"` — message count over time |
| Slow requests | Terms/average aggregation on `duration_ms` or filter `duration_ms:[1000 TO *]` |

Widget types and aggregation controls can vary slightly by Graylog version. Select fields based on the actual messages received in your environment.

## 6. Create a basic event and alert

Create an event definition under **Alerts → Event Definitions**:

- Title: `Repeated application errors`
- Query: `log_level:error AND is_demo:true`
- Search window: last 5 minutes
- Group by: `service_name` (optional)
- Condition: message count greater than 3
- Schedule: every 1 minute

Save and trigger sample errors in the lab. Verify that the event appears. To deliver notifications, configure a notification under **Alerts → Notifications** (for example, email with SMTP configured) and attach it to the event definition.

Do not use this sample threshold as a production alert without tuning it to the normal traffic baseline.

## 7. Set live searchable retention to 365 days

Open **System → Indices → Default index set → Edit**. Under **Rotation and Retention**:

1. Select **Data Tiering**.
2. Set the **maximum age** to **365 days**.
3. Ensure data is **deleted** at the maximum retention age.
4. Do not enable the Enterprise warm tier or archive options for this Open edition lab.
5. Save and re-open the index set to verify the setting.

Graylog performs the rotation and deletion of its own indices. Do not create a second OpenSearch ISM deletion policy over Graylog-managed `graylog_*` indices; competing deletion controllers can desynchronize Graylog's index metadata.

If your UI/account exposes only Legacy retention, use a time-based rotation period (for example, 1 day), retain 365 indices, and choose Delete. This is a day-per-index approximation, so validate the actual age of the oldest searchable message.

## 8. Screenshots for GitHub

After your own Linux deployment works, capture:

1. `docker compose ps` showing running services.
2. Graylog Inputs page with Beats and Syslog inputs running.
3. Search results showing demo application and Syslog events.
4. Infrastructure Operations dashboard.
5. Default index set showing 365-day maximum retention.
6. OpenSearch repository and successful snapshot response.

Redact credentials, API tokens, server public IPs if sensitive, internal DNS names, customer details and real production log content.
