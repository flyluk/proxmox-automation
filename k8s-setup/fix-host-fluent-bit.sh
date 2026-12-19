#!/bin/bash
set -e

echo "Fixing Fluent Bit configuration..."

# Create Lua script to get container name
sudo tee /etc/fluent-bit/docker-name.lua > /dev/null <<'EOF'
function add_container_name(tag, timestamp, record)
    local filepath = record["filepath"]
    if filepath then
        local container_id = filepath:match("/var/lib/docker/containers/([^/]+)/")
        if container_id then
            local handle = io.popen("docker inspect -f '{{.Name}}' " .. container_id .. " 2>/dev/null")
            local container_name = handle:read("*a")
            handle:close()
            if container_name and container_name ~= "" then
                record["container_name"] = container_name:gsub("^/", ""):gsub("\n", "")
                record["container_id"] = container_id:sub(1, 12)
            end
        end
    end
    return 2, timestamp, record
end
EOF

# Create parser file
sudo tee /etc/fluent-bit/parsers.conf > /dev/null <<'EOF'
[PARSER]
    Name   docker
    Format json
    Time_Key time
    Time_Format %Y-%m-%dT%H:%M:%S.%L
    Time_Keep On
EOF

# Fix main config
sudo tee /etc/fluent-bit/fluent-bit.conf > /dev/null <<'EOF'
[SERVICE]
    Flush        5
    Daemon       Off
    Log_Level    info
    Parsers_File parsers.conf

[INPUT]
    Name              tail
    Path              /var/log/syslog
    Tag               host.syslog
    Refresh_Interval  5

[INPUT]
    Name              tail
    Path              /var/log/auth.log
    Tag               host.auth
    Refresh_Interval  5

[INPUT]
    Name              tail
    Path              /var/lib/docker/containers/*/*-json.log
    Parser            docker
    Tag               docker.*
    Refresh_Interval  5
    Path_Key          filepath

[INPUT]
    Name              systemd
    Tag               host.systemd
    Systemd_Filter    _SYSTEMD_UNIT=docker.service

[FILTER]
    Name    modify
    Match   host.*
    Add     hostname ${HOSTNAME}
    Add     log_source host
    Add     log_type system

[FILTER]
    Name    modify
    Match   docker.*
    Add     hostname ${HOSTNAME}
    Add     log_source host
    Add     log_type docker

[FILTER]
    Name    lua
    Match   docker.*
    script  /etc/fluent-bit/docker-name.lua
    call    add_container_name

[OUTPUT]
    Name              opensearch
    Match             *
    Host              192.168.1.50
    Port              9200
    HTTP_User         admin
    HTTP_Passwd       Strong_password1
    Index             host-logs
    Suppress_Type_Name On
    tls               On
    tls.verify        Off
EOF

# Restart Fluent Bit
sudo systemctl restart fluent-bit

echo "✓ Fluent Bit configuration fixed"
echo "Check status: sudo systemctl status fluent-bit"
