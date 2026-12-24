#!/bin/sh

# ============================================================================
# STARGATE-AREA.SH
# Динамически генерирует переключатели по странам на основе SG_COUNTRIES
# По аналогии с RU_* переключателями в stargate-lite.yaml
# Источник: https://raw.githubusercontent.com/Viktor45/mh-templates/refs/heads/main/area/stargate-area.yaml
# Дополнение: https://raw.githubusercontent.com/Viktor45/mh-templates/refs/heads/main/area/user_sh/stargate-area.sh
# ============================================================================

# Запускается только если используется соответствующий конфиг, иначе пропускается
if [ "$CONFIG" = "stargate-area.yaml" ]; then
  # Использование:
  #   SG_COUNTRIES="US,NL,DE,GB,FR,JP,SG,CA,AU,KR,IN,BR,IT,ES,PL"
  #   SG_CODE="false"  # false = фильтр только по FLAG, true = FLAG + CODE
  #   SG_FASTEST="true"  # true = разрешить блоки поиска быстрого
  #   SG_FAILOVER="true" # true = разрешить блоки поиска отказоустойчивого
  #   SG_LOADBALANCE="true" # true = разрешить блоки поиска балансировки нагрузки
  #   SG_HIDDEN="false" # false = все группы видны, true = скрыть автоматические
  # Для каждой страны создаются группы:
  #   XX_AUTO        - автоматический выбор (FASTEST → FAILOVER → AUTO)
  #   XX_LOADBALANCE - балансировка нагрузки
  #   XX_MANUAL      - ручной выбор прокси страны
  #   XX_FASTEST     - самый быстрый прокси страны (url-test) [если SG_FASTEST=true]
  #   XX_FAILOVER    - резервный прокси страны (fallback) [если SG_FAILOVER=true]
  # Дополнительно создаются объединенные группы по всем странам из SG_COUNTRIES
  # одновременно (только если валидных стран две и больше):
  #   AREA_AUTO        - автоматический выбор по всем выбранным странам (AREA_FASTEST → AREA_FAILOVER → AUTO)
  #   AREA_LOADBALANCE - балансировка нагрузки по всем выбранным странам [если SG_LOADBALANCE=true]
  #   AREA_MANUAL      - ручной выбор прокси всех выбранных стран
  #   AREA_FASTEST     - самый быстрый прокси всех выбранных стран (url-test) [если SG_FASTEST=true]
  #   AREA_FAILOVER    - резервный прокси всех выбранных стран (fallback) [если SG_FAILOVER=true]
  # SG_CODE - режим фильтрации прокси по стране
  #   false (по умолчанию) - фильтр только по флагу эмодзи (🇺🇸, 🇩🇪 и т.д.)
  #   true - фильтр по флагу И коду страны (🇺🇸|US, 🇩🇪|DE и т.д.)
  # По умолчанию false, если не установлен
  # SG_HIDDEN - скрывать ли автоматические группы в интерфейсе (true/false)
  #   true - скрыть XX_AUTO, XX_FASTEST, XX_FAILOVER и AREA_AUTO, AREA_FASTEST, AREA_FAILOVER
  #   false (по умолчанию) - показывать все группы
  SG_CODE="${SG_CODE:-false}"
  SG_FASTEST="${SG_FASTEST:-true}"
  SG_FAILOVER="${SG_FAILOVER:-true}"
  SG_LOADBALANCE="${SG_LOADBALANCE:-true}"
  LOADBALANCE_STRATEGY="${LOADBALANCE_STRATEGY:-consistent-hashing}"
  SG_HIDDEN="${SG_HIDDEN:-false}"

  # Карта флагов для кодов стран
  get_flag() {
    case "$1" in
    US) echo "🇺🇸" ;;
    NL) echo "🇳🇱" ;;
    DE) echo "🇩🇪" ;;
    GB) echo "🇬🇧" ;;
    FR) echo "🇫🇷" ;;
    JP) echo "🇯🇵" ;;
    SG) echo "🇸🇬" ;;
    CA) echo "🇨🇦" ;;
    AU) echo "🇦🇺" ;;
    KR) echo "🇰🇷" ;;
    IN) echo "🇮🇳" ;;
    BR) echo "🇧🇷" ;;
    IT) echo "🇮🇹" ;;
    ES) echo "🇪🇸" ;;
    PL) echo "🇵🇱" ;;
    SE) echo "🇸🇪" ;;
    FI) echo "🇫🇮" ;;
    NO) echo "🇳🇴" ;;
    CH) echo "🇨🇭" ;;
    CZ) echo "🇨🇿" ;;
    UA) echo "🇺🇦" ;;
    TR) echo "🇹🇷" ;;
    IL) echo "🇮🇱" ;;
    AE) echo "🇦🇪" ;;
    *) echo "" ;;
    esac
  }

  # Получить название страны для отображения
  get_country_name() {
    case "$1" in
    US) echo "США" ;;
    NL) echo "Нидерланды" ;;
    DE) echo "Германия" ;;
    GB) echo "Великобритания" ;;
    FR) echo "Франция" ;;
    JP) echo "Япония" ;;
    SG) echo "Сингапур" ;;
    CA) echo "Канада" ;;
    AU) echo "Австралия" ;;
    KR) echo "Южная Корея" ;;
    IN) echo "Индия" ;;
    BR) echo "Бразилия" ;;
    IT) echo "Италия" ;;
    ES) echo "Испания" ;;
    PL) echo "Польша" ;;
    SE) echo "Швеция" ;;
    FI) echo "Финляндия" ;;
    NO) echo "Норвегия" ;;
    CH) echo "Швейцария" ;;
    CZ) echo "Чехия" ;;
    UA) echo "Украина" ;;
    TR) echo "Турция" ;;
    IL) echo "Израиль" ;;
    AE) echo "ОАЭ" ;;
    *) echo "$1" ;;
    esac
  }

  # Родительный падеж названия страны для комментариев в фильтрах
  get_country_name_gen() {
    case "$1" in
    US) echo "США" ;;
    NL) echo "Нидерландов" ;;
    DE) echo "Германии" ;;
    GB) echo "Великобритании" ;;
    FR) echo "Франции" ;;
    JP) echo "Японии" ;;
    SG) echo "Сингапура" ;;
    CA) echo "Канады" ;;
    AU) echo "Австралии" ;;
    KR) echo "Южной Кореи" ;;
    IN) echo "Индии" ;;
    BR) echo "Бразилии" ;;
    IT) echo "Италии" ;;
    ES) echo "Испании" ;;
    PL) echo "Польши" ;;
    SE) echo "Швеции" ;;
    FI) echo "Финляндии" ;;
    NO) echo "Норвегии" ;;
    CH) echo "Швейцарии" ;;
    CZ) echo "Чехии" ;;
    UA) echo "Украины" ;;
    TR) echo "Турции" ;;
    IL) echo "Израиля" ;;
    AE) echo "ОАЭ" ;;
    *) echo "$1" ;;
    esac
  }

  # Если SG_COUNTRIES не задан - выходим без ошибок
  if [ -z "$SG_COUNTRIES" ]; then
    echo "stargate-area.sh: SG_COUNTRIES not set, skipping area groups generation"
    # Пустые переменные чтобы envsubst не упал
    AREA_GROUPS_BLOCK=""
    AREA_GROUPS_LIST=""
    AREA_SELECTOR_PROXIES=""
    export AREA_GROUPS_BLOCK AREA_GROUPS_LIST AREA_SELECTOR_PROXIES
    return 2>/dev/null || true
    exit 0
  fi

  AREA_GROUPS_BLOCK=""
  AREA_GROUPS_LIST=""
  AREA_SELECTOR_PROXIES=""
  AREA_VALID_COUNT=0
  ALL_FILTER_PARTS=""
  ALL_CODES=""

  # Разбиваем SG_COUNTRIES по запятой во временный файл
  echo "$SG_COUNTRIES" | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | grep -v '^$' >/tmp/.area_countries.$$

  while read -r CODE; do
    [ -z "$CODE" ] && continue

    CODE=$(echo "$CODE" | tr '[:lower:]' '[:upper:]')
    FLAG=$(get_flag "$CODE")
    COUNTRY_NAME=$(get_country_name "$CODE")
    COUNTRY_NAME_GEN=$(get_country_name_gen "$CODE")

    if [ -z "$FLAG" ]; then
      echo "stargate-area.sh: Unknown country code '$CODE', skipping"
      continue
    fi

    echo "stargate-area.sh: Generating groups for $CODE ($COUNTRY_NAME) $FLAG"

    # --------------------------------------------------------------------------
    # Генерируем AREA_GROUPS_LIST - список групп для proxy_list_all
    # --------------------------------------------------------------------------
    AREA_GROUPS_LIST="${AREA_GROUPS_LIST}
  - ${CODE}_AUTO"
    if [ "$SG_LOADBALANCE" = "true" ]; then
      AREA_GROUPS_LIST="${AREA_GROUPS_LIST}
  - ${CODE}_LOADBALANCE"
    fi
    AREA_GROUPS_LIST="${AREA_GROUPS_LIST}
  - ${CODE}_MANUAL
"

    # --------------------------------------------------------------------------
    # Генерируем AREA_SELECTOR_PROXIES - список для SELECTOR proxies
    # --------------------------------------------------------------------------
    AREA_SELECTOR_PROXIES="${AREA_SELECTOR_PROXIES}      - ${CODE}_AUTO"
    if [ "$SG_LOADBALANCE" = "true" ]; then
      AREA_SELECTOR_PROXIES="${AREA_SELECTOR_PROXIES}
      - ${CODE}_LOADBALANCE"
    fi
    AREA_SELECTOR_PROXIES="${AREA_SELECTOR_PROXIES}
      - ${CODE}_MANUAL
"

    # Определяем фильтр в зависимости от SG_CODE
    # SG_CODE=false → только флаг: "(?i)🇺🇸"
    # SG_CODE=true  → флаг + код: "(?i)🇺🇸|US"
    if [ "$SG_CODE" = "true" ]; then
      FILTER_PATTERN="${FLAG}|${CODE}"
      FILTER_COMMENT="Только серверы ${COUNTRY_NAME_GEN} (флаг или код)"
    else
      FILTER_PATTERN="(?i)${FLAG}"
      FILTER_COMMENT="Только серверы ${COUNTRY_NAME_GEN} (флаг)"
    fi

    # Части общего фильтра и коды для объединенных групп всех выбранных стран
    AREA_VALID_COUNT=$((AREA_VALID_COUNT + 1))
    if [ -z "$ALL_CODES" ]; then
      ALL_CODES="${CODE}"
    else
      ALL_CODES="${ALL_CODES}, ${CODE}"
    fi
    if [ "$SG_CODE" = "true" ]; then
      ALL_FILTER_PARTS="${ALL_FILTER_PARTS:+${ALL_FILTER_PARTS}|}${FLAG}|${CODE}"
    else
      ALL_FILTER_PARTS="${ALL_FILTER_PARTS:+${ALL_FILTER_PARTS}|}${FLAG}"
    fi

    # --------------------------------------------------------------------------
    # Генерируем AREA_GROUPS_BLOCK - блоки proxy-groups для каждой страны
    # --------------------------------------------------------------------------

    # Формируем список прокси для AUTO в зависимости от настроек FASTEST и FAILOVER
    AUTO_PROXIES_LIST=""
    if [ "$SG_FASTEST" = "true" ]; then
      AUTO_PROXIES_LIST="${AUTO_PROXIES_LIST}
      - ${CODE}_FASTEST"
    fi
    if [ "$SG_FAILOVER" = "true" ]; then
      AUTO_PROXIES_LIST="${AUTO_PROXIES_LIST}
      - ${CODE}_FAILOVER"
    fi
    # если первые два отказали - перейти на основной AUTO для сохранения связности
    AUTO_PROXIES_LIST="${AUTO_PROXIES_LIST}
      - AUTO"

    AREA_GROUPS_BLOCK="${AREA_GROUPS_BLOCK}
    # --------------------------------------------------------------------------
    # ${COUNTRY_NAME} ($CODE) ПРОКСИ-ГРУППЫ $FLAG
    # --------------------------------------------------------------------------
    # ${CODE}_AUTO - полностью автоматический выбор (${COUNTRY_NAME})
  - name: ${CODE}_AUTO
    type: fallback        # Переключение при отказе
    hidden: ${SG_HIDDEN}  # Скрыть в интерфейсе
    proxies:
      ${AUTO_PROXIES_LIST}
    <<: *health_check    # Параметры проверки
"
    # Добавляем блок LOADBALANCE, только если он включен
    if [ "$SG_LOADBALANCE" = "true" ]; then
      AREA_GROUPS_BLOCK="${AREA_GROUPS_BLOCK}
    # ${CODE}_LOADBALANCE - распределение нагрузки (${COUNTRY_NAME})
  - name: ${CODE}_LOADBALANCE
    type: load-balance              # Балансировка нагрузки
    strategy: ${LOADBALANCE_STRATEGY}
    include-all: true
    empty-fallback: ${GROUP_EMPTY_FALLBACK:-REJECT}    # Прокси при пустой группе
    filter: \"${FILTER_PATTERN}\"
    exclude-type: *exclude_wg       # WG отдельно в AWG
    exclude-filter: *exclude_ru     # Исключить российские серверы
    <<: *health_check               # Параметры тестирования
    hidden: false                   # Показывать в интерфейсе
"
    fi
      AREA_GROUPS_BLOCK="${AREA_GROUPS_BLOCK}
    # ${CODE}_MANUAL - ручной выбор прокси (${COUNTRY_NAME})
  - name: ${CODE}_MANUAL
    type: select    # Ручной выбор
    include-all: true
    empty-fallback: ${GROUP_EMPTY_FALLBACK:-REJECT}    # Прокси при пустой группе
    filter: '${FILTER_PATTERN}'    # ${FILTER_COMMENT}
"

    # Добавляем блок FASTEST, только если он включен
    if [ "$SG_FASTEST" = "true" ]; then
      AREA_GROUPS_BLOCK="${AREA_GROUPS_BLOCK}
    # ${CODE}_FASTEST - самый быстрый прокси (${COUNTRY_NAME})
  - name: ${CODE}_FASTEST
    type: url-test    # Тестирование скорости
    include-all: true
    empty-fallback: ${GROUP_EMPTY_FALLBACK:-REJECT}    # Прокси при пустой группе
    filter: \"${FILTER_PATTERN}\"    # ${FILTER_COMMENT}
    exclude-type: *exclude_wg    # WG отдельно в AWG
    exclude-filter: *exclude_ru  # Исключить российские серверы
    hidden: ${SG_HIDDEN}         # Скрыть в интерфейсе
    <<: *url_test    # Параметры тестирования
"
    fi

    # Добавляем блок FAILOVER, только если он включен
    if [ "$SG_FAILOVER" = "true" ]; then
      AREA_GROUPS_BLOCK="${AREA_GROUPS_BLOCK}
    # ${CODE}_FAILOVER - резервный прокси (${COUNTRY_NAME})
  - name: ${CODE}_FAILOVER
    type: fallback    # Переключение при отказе
    include-all: true
    empty-fallback: ${GROUP_EMPTY_FALLBACK:-REJECT}    # Прокси при пустой группе
    filter: \"${FILTER_PATTERN}\"    # ${FILTER_COMMENT}
    exclude-type: *exclude_wg    # WG отдельно в AWG
    exclude-filter: *exclude_ru     # Исключить российские серверы
    hidden: ${SG_HIDDEN}         # Скрыть в интерфейсе
    <<: *health_check    # Параметры проверки
"
    fi

  done </tmp/.area_countries.$$

  rm -f /tmp/.area_countries.$$

  # --------------------------------------------------------------------------
  # Объединенные группы по всем выбранным странам (AREA_*)
  # --------------------------------------------------------------------------
  # Две и больше валидных страны: иначе AREA_* полностью дублирует группу этой страны
  if [ "$AREA_VALID_COUNT" -ge 2 ]; then
    echo "stargate-area.sh: Generating combined AREA groups for $ALL_CODES"

    # Общий фильтр - объединение шаблонов всех стран
    if [ "$SG_CODE" = "true" ]; then
      ALL_FILTER="${ALL_FILTER_PARTS}"
      ALL_FILTER_COMMENT="Серверы выбранных стран (флаг или код)"
    else
      ALL_FILTER="(?i)${ALL_FILTER_PARTS}"
      ALL_FILTER_COMMENT="Серверы выбранных стран (флаг)"
    fi

    # --------------------------------------------------------------------------
    # Списки для proxy_list_all и SELECTOR - объединенные группы идут первыми
    # --------------------------------------------------------------------------
    COMBINED_LIST="
  - AREA_AUTO"
    if [ "$SG_LOADBALANCE" = "true" ]; then
      COMBINED_LIST="${COMBINED_LIST}
  - AREA_LOADBALANCE"
    fi
    COMBINED_LIST="${COMBINED_LIST}
  - AREA_MANUAL
"

    COMBINED_PROXIES="      - AREA_AUTO"
    if [ "$SG_LOADBALANCE" = "true" ]; then
      COMBINED_PROXIES="${COMBINED_PROXIES}
      - AREA_LOADBALANCE"
    fi
    COMBINED_PROXIES="${COMBINED_PROXIES}
      - AREA_MANUAL
"

    # --------------------------------------------------------------------------
    # Блоки proxy-groups объединенных стран
    # --------------------------------------------------------------------------

    # Формируем список прокси для AREA_AUTO в зависимости от настроек FASTEST и FAILOVER
    AREA_AUTO_PROXIES=""
    if [ "$SG_FASTEST" = "true" ]; then
      AREA_AUTO_PROXIES="${AREA_AUTO_PROXIES}
      - AREA_FASTEST"
    fi
    if [ "$SG_FAILOVER" = "true" ]; then
      AREA_AUTO_PROXIES="${AREA_AUTO_PROXIES}
      - AREA_FAILOVER"
    fi
    # если выбранные страны недоступны - перейти на общий AUTO для сохранения связности
    AREA_AUTO_PROXIES="${AREA_AUTO_PROXIES}
      - AUTO"

    COMBINED_BLOCK="
    # --------------------------------------------------------------------------
    # ОБЪЕДИНЕННЫЕ ГРУППЫ ВЫБРАННЫХ СТРАН (${ALL_CODES})
    # --------------------------------------------------------------------------
    # AREA_AUTO - полностью автоматический выбор (все выбранные страны)
  - name: AREA_AUTO
    type: fallback    # Переключение при отказе
    hidden: ${SG_HIDDEN}  # Скрыть в интерфейсе
    proxies:
      ${AREA_AUTO_PROXIES}
    <<: *health_check    # Параметры проверки
"
    if [ "$SG_LOADBALANCE" = "true" ]; then
      COMBINED_BLOCK="${COMBINED_BLOCK}
    # AREA_LOADBALANCE - распределение нагрузки (все выбранные страны)
  - name: AREA_LOADBALANCE
    type: load-balance              # Балансировка нагрузки
    strategy: ${LOADBALANCE_STRATEGY}
    include-all: true
    empty-fallback: ${GROUP_EMPTY_FALLBACK:-REJECT}    # Прокси при пустой группе
    filter: \"${ALL_FILTER}\"
    exclude-type: *exclude_wg       # WG отдельно в AWG
    exclude-filter: *exclude_ru     # Исключить российские серверы
    <<: *health_check               # Параметры тестирования
    hidden: false                   # Показывать в интерфейсе
"
    fi
    COMBINED_BLOCK="${COMBINED_BLOCK}
    # AREA_MANUAL - ручной выбор прокси (все выбранные страны)
  - name: AREA_MANUAL
    type: select    # Ручной выбор
    include-all: true
    empty-fallback: ${GROUP_EMPTY_FALLBACK:-REJECT}    # Прокси при пустой группе
    filter: '${ALL_FILTER}'    # ${ALL_FILTER_COMMENT}
"

    if [ "$SG_FASTEST" = "true" ]; then
      COMBINED_BLOCK="${COMBINED_BLOCK}
    # AREA_FASTEST - самый быстрый прокси (все выбранные страны)
  - name: AREA_FASTEST
    type: url-test    # Тестирование скорости
    include-all: true
    empty-fallback: ${GROUP_EMPTY_FALLBACK:-REJECT}    # Прокси при пустой группе
    filter: \"${ALL_FILTER}\"    # ${ALL_FILTER_COMMENT}
    hidden: ${SG_HIDDEN}         # Скрыть в интерфейсе
    exclude-type: *exclude_wg    # WG отдельно в AWG
    exclude-filter: *exclude_ru     # Исключить российские серверы
    <<: *url_test    # Параметры тестирования
"
    fi

    if [ "$SG_FAILOVER" = "true" ]; then
      COMBINED_BLOCK="${COMBINED_BLOCK}
    # AREA_FAILOVER - резервный прокси (все выбранные страны)
  - name: AREA_FAILOVER
    type: fallback    # Переключение при отказе
    include-all: true
    empty-fallback: ${GROUP_EMPTY_FALLBACK:-REJECT}    # Прокси при пустой группе
    filter: \"${ALL_FILTER}\"    # ${ALL_FILTER_COMMENT}
    hidden: ${SG_HIDDEN}         # Скрыть в интерфейсе
    exclude-type: *exclude_wg    # WG отдельно в AWG
    exclude-filter: *exclude_ru     # Исключить российские серверы
    <<: *health_check    # Параметры проверки
"
    fi

    # Объединенные группы добавляем перед группами отдельных стран
    AREA_GROUPS_LIST="${COMBINED_LIST}${AREA_GROUPS_LIST}"
    AREA_SELECTOR_PROXIES="${COMBINED_PROXIES}${AREA_SELECTOR_PROXIES}"
    AREA_GROUPS_BLOCK="${COMBINED_BLOCK}${AREA_GROUPS_BLOCK}"
  elif [ "$AREA_VALID_COUNT" -eq 1 ]; then
    echo "stargate-area.sh: Only one valid country, combined AREA groups skipped"
  fi

  # Экспортируем переменные для использования в шаблоне
  export AREA_GROUPS_BLOCK
  export AREA_GROUPS_LIST
  export AREA_SELECTOR_PROXIES

  echo "stargate-area.sh: Area groups generated successfully"
fi
