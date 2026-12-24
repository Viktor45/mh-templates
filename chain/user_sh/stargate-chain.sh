#!/bin/sh

# ============================================================================
# STARGATE-CHAIN.SH
# Автоматические цепочки через российские серверы
# Источник: https://raw.githubusercontent.com/Viktor45/mh-templates/refs/heads/main/chain/stargate-chain.yaml
# Дополнение: https://raw.githubusercontent.com/Viktor45/mh-templates/refs/heads/main/chain/user_sh/stargate-chain.sh
# ============================================================================

# Запускается только если используется соответствующий конфиг, иначе пропускается
if [ "$CONFIG" = "stargate-chain.yaml" ]; then

# Для миграции (совместимости) с предыдущих версий, если нужно изменить URL или ожидаемый статус, а их не указали в переменных окружения
# Экспортируем, чтобы значения были видны через printenv в set_default_var
export HEALTH_CHECK_URL="${HEALTH_CHECK_URL:-https://www.gstatic.com/generate_204}"
export HEALTH_CHECK_EXPECTED_STATUS="${HEALTH_CHECK_EXPECTED_STATUS:-204}"
export PROVIDER_INTERVAL="${PROVIDER_INTERVAL:-3600}"

# Перепишем оригинальные переменные подписок на свои,
# чтобы не зависеть от внезапных изменений в entrypoint.sh

# Провайдеры user_proxies/, которые entrypoint добавил до запуска user_sh,
# сохраняем при пересборке PROVIDERS_BLOCK/PROVIDERS_LIST
CHAIN_USER_PROXIES_BLOCK=""
CHAIN_USER_PROXIES_LIST=""
if [ -n "${PROVIDERS_BLOCK:-}" ]; then
    CHAIN_USER_PROXIES_BLOCK=$(printf '%s\n' "$PROVIDERS_BLOCK" | awk '
        /^  [^ ]/ {
            keep = ($0 ~ /^  USER_PROXY_[A-Za-z0-9_-]*:$/)
        }
        keep { print }
    ')
fi
if [ -n "${PROVIDERS_LIST:-}" ]; then
    CHAIN_USER_PROXIES_LIST=$(printf '%s\n' "$PROVIDERS_LIST" | grep '^      - USER_PROXY_' || true)
fi

PROVIDERS_BLOCK=""
PROVIDERS_LIST=""

# Значение переменной с необязательным суффиксом _<имя_провайдера>
# Сначала ищем PROVIDER_<ПАРАМЕТР>_<ИМЯ>, затем общий PROVIDER_<ПАРАМЕТР>
set_default_var() {
    local name="$1"
    local var="$2"
    local value

    value="$(printenv "${var}_${name}")"
    [ -z "$value" ] && value="$(printenv "$var")"

    printf '%s' "$value"
}

# YAML-кавычки для значения (аналог yaml_quote из entrypoint.sh)
chain_yaml_quote() {
    sed 's/\\/\\\\/g; s/"/\\"/g; s/.*/"&"/'
}

# Список YAML из строки с разделителем (аналог format_yaml_list из entrypoint.sh)
# Аргументы: значение, отступ, разделитель, кавычки (1/0), раскрытие ENV (1/0)
chain_format_list() {
    local value="$1"
    local indent="${2:-2}"
    local separator="${3:-|}"
    local quote="${4:-0}"
    local expand="${5:-1}"

    if [ "$expand" = "1" ]; then
        eval "value=\"$value\""
    fi

    printf '%s\n' "$value" |
        tr "$separator" '\n' |
        while IFS= read -r item; do
            item=$(printf '%s' "$item" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
            [ -n "$item" ] || continue
            if [ "$quote" = "1" ]; then
                item=$(printf '%s' "$item" | chain_yaml_quote)
            fi
            printf '\n%*s- %s' "$indent" '' "$item"
        done
}

# Блок health-check провайдера с возможностью точечного переопределения
build_health_check() {
    local name="$1"
    local health_check_enable="$(set_default_var "$name" "HEALTH_CHECK_ENABLE")"
    local health_check_url="$(set_default_var "$name" "HEALTH_CHECK_URL")"
    local health_check_interval="$(set_default_var "$name" "HEALTH_CHECK_INTERVAL")"
    local health_check_timeout="$(set_default_var "$name" "HEALTH_CHECK_TIMEOUT")"
    local health_check_lazy="$(set_default_var "$name" "HEALTH_CHECK_LAZY")"
    local health_check_expected_status="$(set_default_var "$name" "HEALTH_CHECK_EXPECTED_STATUS")"

    printf '%s' "    health-check:
      enable: ${health_check_enable}
      url: ${health_check_url}
      interval: ${health_check_interval}
      timeout: ${health_check_timeout}
      lazy: ${health_check_lazy}
      expected-status: ${health_check_expected_status}
"
}

# Кастомные HTTP-заголовки провайдера.
# PROVIDER_HEADER_<ИМЯ> или PROVIDER_HEADER - пары через = или :, разделены | или #
# Если пользователь передал свой x-hwid - системный HWID не добавляется
build_headers() {
    local name="$1"
    local headers_raw="$(set_default_var "$name" "PROVIDER_HEADER")"
    local custom_headers=""
    local h_key
    local h_val

    if [ -n "$headers_raw" ]; then
        headers_raw=$(printf '%s' "$headers_raw" | tr '#' '|')
        OLDIFS=$IFS; IFS='|'
        for pair in $headers_raw; do
            [ -z "$pair" ] && continue
            case "$pair" in
                *=*) h_key="${pair%%=*}"; h_val="${pair#*=}" ;;
                *:*) h_key="${pair%%:*}"; h_val="${pair#*:}" ;;
                *) continue ;;
            esac
            # Очищаем пробелы по краям (так что можно писать с пробелами вокруг |)
            h_key=$(printf '%s' "$h_key" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
            h_val=$(printf '%s' "$h_val" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//; s/"/\\"/g')
            [ -n "$h_key" ] && [ -n "$h_val" ] && custom_headers="${custom_headers}
      ${h_key}:
      - \"${h_val}\""
        done
        IFS=$OLDIFS
    fi

    local hwid_header=""
    if ! echo "$headers_raw" | grep -qi "x-hwid"; then
        hwid_header="
      x-hwid:
      - $HWID"
    fi

    printf '%s' "${hwid_header}${custom_headers}"
}

# Индивидуальные override-параметры провайдера.
# Только с суффиксом _<ИМЯ>: PROVIDER_UDP_<ИМЯ>, PROVIDER_TFO_<ИМЯ> и т.д.
build_override() {
    local name="$1"
    local override=""
    local value
    local param
    local var

    for param in tfo mptcp udp udp-over-tcp down up skip-cert-verify name-cert-verify dialer-proxy additional-prefix additional-suffix; do
        var="PROVIDER_$(printf '%s' "$param" | tr '[:lower:]-' '[:upper:]_')_${name}"
        value="$(printenv "$var")"
        [ -n "$value" ] || continue

        case "$param" in
            # boolean параметры без кавычек
            tfo|mptcp|udp|udp-over-tcp|skip-cert-verify)
                override="${override}"$'\n'"      ${param}: ${value}" ;;
            *)
                override="${override}"$'\n'"      ${param}: \"${value}\"" ;;
        esac
    done

    # override-expr: список выражений yq для узлов провайдера, разделитель #
    # Общая PROVIDER_OVERRIDE_EXPR и индивидуальная PROVIDER_OVERRIDE_EXPR_<ИМЯ>
    local override_expr_raw="$(set_default_var "$name" "PROVIDER_OVERRIDE_EXPR")"
    if [ -n "$override_expr_raw" ]; then
        local override_expr_yaml="$(chain_format_list "$override_expr_raw" 8 '#' 1 0)"
        if [ -n "$override_expr_yaml" ]; then
            override="${override}"$'\n'"      override-expr:${override_expr_yaml}"
        fi
    fi

    [ -n "$override" ] && printf '%s' "    override:${override}"
    return 0
}

# Функция для добавления подписки по HTTP (SUB1, SUB2 и т.д.), теперь с HWID
add_http_provider() {
    local name="$1"
    local url="$2"
    local quoted_url
    quoted_url=$(printf '%s' "$url" | chain_yaml_quote)
    local filter="$(set_default_var "$name" "PROVIDER_FILTER")"
    local exclude_filter="$(set_default_var "$name" "PROVIDER_EXCLUDE_FILTER")"
    local exclude_type="$(set_default_var "$name" "PROVIDER_EXCLUDE_TYPE")"
    local provider_interval="$(set_default_var "$name" "PROVIDER_INTERVAL")"

    local sub_params="
    interval: ${provider_interval}
    header:$(build_headers "$name")"

    [ -n "$filter" ] && sub_params="${sub_params}"$'\n'"    filter: \"${filter}\""
    [ -n "$exclude_filter" ] && sub_params="${sub_params}"$'\n'"    exclude-filter: \"${exclude_filter}\""
    [ -n "$exclude_type" ] && sub_params="${sub_params}"$'\n'"    exclude-type: \"${exclude_type}\""

    local override="$(build_override "$name")"
    [ -n "$override" ] && sub_params="${sub_params}"$'\n'"${override}"

    PROVIDERS_BLOCK="${PROVIDERS_BLOCK}  ${name}:
    type: http
    url: ${quoted_url}${sub_params}
$(build_health_check "$name")
"
    PROVIDERS_LIST="${PROVIDERS_LIST}      - ${name}
"
}

# Функция для создания "цепочек": иностранные серверы → через российский прокси
# Эти провайдеры автоматически перенаправляют трафик через RU_AUTO
# health-check у нас критичный для логики, поэтому его всегда используем
add_http_chain_provider() {
    local name="$1"
    local url="$2"
    local chain_name="${name}-via-ru"
    local quoted_url
    quoted_url=$(printf '%s' "$url" | chain_yaml_quote)
    local provider_interval="$(set_default_var "$name" "PROVIDER_INTERVAL")"

    local sub_params="
    interval: ${provider_interval}
    header:$(build_headers "$name")"

    # override-expr из тех же переменных, что и у обычного провайдера:
    # выражения применяются после фиксированных override-полей цепочки
    local override_expr_yaml=""
    local override_expr_raw="$(set_default_var "$name" "PROVIDER_OVERRIDE_EXPR")"
    if [ -n "$override_expr_raw" ]; then
        override_expr_yaml="$(chain_format_list "$override_expr_raw" 8 '#' 1 0)"
    fi
    [ -n "$override_expr_yaml" ] && override_expr_yaml="
      override-expr:${override_expr_yaml}"

    PROVIDERS_CHAIN_BLOCK="${PROVIDERS_CHAIN_BLOCK}  ${chain_name}:
    type: http
    url: ${quoted_url}${sub_params}
    override:
      dialer-proxy: RU_AUTO           # Сначала идем через RU_AUTO
      exclude-filter: *exclude_ru     # Исключаем RU, чтобы не ходить петлями
      exclude-type: *exclude_wg       # WG исключен${override_expr_yaml}
$(build_health_check "$name")
"
    PROVIDERS_CHAIN_LIST="${PROVIDERS_CHAIN_LIST}      - ${chain_name}
"
}

# Это наши переменные блоков цепочек для шаблона stargate-chain.yaml
PROVIDERS_CHAIN_BLOCK=""
PROVIDERS_CHAIN_LIST=""

while IFS='=' read -r name value; do
  case "$name" in
    SUB[0-9]*)
        # Добавляем обычный провайдер
      add_http_provider "$name" "$value"
        # Добавляем цепочку для этого же источника
      add_http_chain_provider "$name" "$value"
      ;;
    SRV[0-9]*)
        # SRV с http(s)-ссылкой или deeplink-схемой (happ/v2raytun/incy) - это подписка,
        # как и SUB*, обрабатываем так же (паритет с entrypoint.sh, который
        # направляет такие SRV в HTTPVehicle и вызывает hpwnr)
      srv_scheme=$(printf '%s' "$value" | sed 's/:.*//' | tr '[:upper:]' '[:lower:]')
      case "$srv_scheme" in
        http|https|happ|v2raytun|incy)
          add_http_provider "$name" "$value"
          add_http_chain_provider "$name" "$value"
          ;;
      esac
      ;;
  esac
done << EOF
$(env)
EOF

# Восстановим провайдеры, которые entrypoint.sh сгенерировал до запуска user_sh:
# AWG/VETH теперь inline-провайдеры (без файлов awg.yaml/veth.yaml),
# SRV по-прежнему подключается из srv_file (только если там есть содержимое)
if [ -n "${AWG_PROXIES:-}" ]; then
  add_provider "AWG" "inline" "$AWG_PROXIES"
fi

if [ -n "$CHAIN_USER_PROXIES_BLOCK" ]; then
  PROVIDERS_BLOCK="${PROVIDERS_BLOCK}${CHAIN_USER_PROXIES_BLOCK}
"
fi
if [ -n "$CHAIN_USER_PROXIES_LIST" ]; then
  PROVIDERS_LIST="${PROVIDERS_LIST}${CHAIN_USER_PROXIES_LIST}
"
fi

# -s, а не -f: entrypoint подключает srv_file только если там есть обычные URI
if [ -n "${srv_file:-}" ] && [ -s "$srv_file" ]; then
  add_provider "SRV" "file" "$srv_file"
fi

if [ -n "${VETH_PROXIES:-}" ]; then
  add_provider "VETH" "inline" "$VETH_PROXIES"
fi

# Экспортируем свои переменные для использования в stargate-chain.yaml, остальные переменные экспортируются внутри entrypoint.sh
export PROVIDERS_CHAIN_BLOCK
export PROVIDERS_CHAIN_LIST

fi
