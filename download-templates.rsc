# ============================================================================
# СКАЧИВАНИЕ ШАБЛОНОВ MH-TEMPLATES НА ROUTEROS 7
# Скачивает сразу все шаблоны вместе со скриптами user_sh (.sh) из репозитория
# GitHub в пути по умолчанию из документации проекта (переменные в начале файла)
# Существующие файлы заменяются, сбой одного файла не прерывает остальные
# Требуется RouterOS 7 и доступ к интернету с роутера
# Запуск: загрузите файл на роутер и выполните в терминале
#   /import file-name=download-templates.rsc
# либо вставьте содержимое файла в терминал целиком
# Документация: https://github.com/Viktor45/mh-templates
# Источник: https://raw.githubusercontent.com/Viktor45/mh-templates/refs/heads/main/download-templates.rsc
# ============================================================================

# ============================================================================
# === НАСТРОЙКИ ===
# ============================================================================

# Базовый URL репозитория - менять не нужно, пока используется ветка main.
# Загрузка идет по https без проверки сертификата (у fetch check-certificate=no
# по умолчанию) - так скрипт работает даже при сбитой дате на роутере
:local repoUrl "https://raw.githubusercontent.com/Viktor45/mh-templates/refs/heads/main";

# Корневая папка контейнера на роутере - путь из документации проекта.
# Если контейнер развернут в другом хранилище - поменяйте путь здесь.
# Папки template и user_sh должны существовать: fetch не создает папки
:local baseDir "/usb1/docker_configs/mihomo_mikrotik";

# Подпапки шаблонов и скриптов - менять не нужно
:local templateDir ($baseDir . "/template/");
:local userShDir ($baseDir . "/user_sh/");

# Список файлов: {путь в репозитории; путь на роутере}
# ai-dev.yaml в списке нет - набор правил загружает сам mihomo в rule-sets
:local files {
  {"stargate.yaml"; ($templateDir . "stargate.yaml")};
  {"stargate-lite.yaml"; ($templateDir . "stargate-lite.yaml")};
  {"stargate-mini.yaml"; ($templateDir . "stargate-mini.yaml")};
  {"stargate-nano.yaml"; ($templateDir . "stargate-nano.yaml")};
  {"area/stargate-area.yaml"; ($templateDir . "stargate-area.yaml")};
  {"area/user_sh/stargate-area.sh"; ($userShDir . "stargate-area.sh")};
  {"chain/stargate-chain.yaml"; ($templateDir . "stargate-chain.yaml")};
  {"chain/user_sh/stargate-chain.sh"; ($userShDir . "stargate-chain.sh")}
};

# ============================================================================
# === ПРОВЕРКА ПАПОК ===
# ============================================================================

# В /file имена хранятся без ведущего слеша - приводим путь к их виду.
# Если папка не видна в /file, загрузки в нее упадут с ошибкой
:local baseDirCheck $baseDir;
:if ([:pick $baseDirCheck 0 1] = "/") do={
  :set baseDirCheck [:pick $baseDirCheck 1 [:len $baseDirCheck]];
};
:if ([:len [/file find where name~("^" . $baseDirCheck)]] = 0) do={
  :put ("ВНИМАНИЕ: папка " . $baseDir . " не видна в /file - проверьте baseDir и наличие папок template и user_sh");
};

# ============================================================================
# === ЗАГРУЗКА ФАЙЛОВ ===
# ============================================================================

:local okCount 0;
:local failCount 0;

:foreach item in=$files do={
  :local src ($item->0);
  :local dst ($item->1);
  # В /file имена без ведущего слеша - приводим путь сохранения к их виду
  :local checkName $dst;
  :if ([:pick $checkName 0 1] = "/") do={
    :set checkName [:pick $checkName 1 [:len $checkName]];
  };
  :local existed ([:len [/file find where name=$checkName]] > 0);
  :if ($existed) do={
    :put ("Заменяю: " . $dst);
  } else={
    :put ("Скачиваю: " . $dst);
  };
  :local fetched false;
  :do {
    /tool fetch url=($repoUrl . "/" . $src) dst-path=$dst;
    :set fetched true;
  } on-error={
    :put ("  ОШИБКА: " . $src . " не скачался - проверьте интернет и что папка назначения существует");
  };
  :if ($fetched) do={
    :set okCount ($okCount + 1);
  } else={
    :set failCount ($failCount + 1);
  };
};

# ============================================================================
# === ИТОГИ ===
# ============================================================================

:put "";
:put ("Готово: успешно " . $okCount . ", с ошибками " . $failCount . ", всего файлов " . [:len $files]);
:if ($failCount > 0) do={
  :put ("Часть файлов не скачалась - проверьте интернет и запустите скрипт снова, существующие файлы будут заменены");
}
:put ("Дальше: задайте нужный шаблон в переменной CONFIG списка MIHOMO и перезапустите контейнер (см. документацию проекта)");
