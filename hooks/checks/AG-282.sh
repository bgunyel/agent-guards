#!/bin/bash
# THE ISSUE FILE OF AG-282: a commit or a push that holds any part of a value
# from an .env file of the folders the owner names, or of the repository it is
# made in, is refused, by a git hook installed once per computer.
#
# WHAT IS DRIVEN is the installer, hooks/env-guard/install.py, in a made-up
# computer under the fixtures -- a home folder of its own, holding a folder of
# repositories -- and then git itself: the commits, merges and pushes a person
# or an agent would run, which reach the hook the installer put there. The
# comparison program is also driven on its own, through standard input.
#
# NOTHING HERE READS OR CHANGES THE REAL HOME FOLDER OR GIT CONFIGURATION.
# Every command runs under `env -i` with the made-up home. The .env files hold
# made-up values and reserved names only.

section "=== issue AG-282: no .env value leaves in a commit or a push ==="

AG282="$FIXTURES/ag282"
mkdir -p "$AG282"
AG282_PATH=$PATH
AG282_HOME=
AG282_OUT=
AG282_ST=
# What a fixture step that runs without the hook failed to do. A step that fails
# silently leaves a check that passes over nothing; the end of the file asks.
AG282_BROKEN=

# A command of the made-up computer: nothing of the caller's environment.
ag282_env() {  # ag282_env <command>...
  env -i HOME="$AG282_HOME" PATH="$AG282_PATH" LC_ALL=C.UTF-8 GIT_CONFIG_NOSYSTEM=1 \
    "$@"
}
# A made-up computer: a home folder, `src` in it holding the repositories.
ag282_machine() {  # ag282_machine <name> -- becomes the current computer
  AG282_HOME="$AG282/$1/home"
  rm -rf -- "$AG282/$1"
  mkdir -p "$AG282_HOME/src"
  ag282_env git config --global user.name fixture
  ag282_env git config --global user.email fixture@example.invalid
  ag282_env git config --global init.defaultBranch main
}
ag282_install() {  # ag282_install [option]... -- the installer, over `src` unless told otherwise
  ag282_env python3 "$HOOKS/env-guard/install.py" "$@" 2>&1
}
ag282_repo() {  # ag282_repo <name> -- a repository under src with one commit, made before any hook
  local d="$AG282_HOME/src/$1"
  mkdir -p "$d"
  ( cd "$d" && ag282_env git init -q && printf '.env\n.env.*\n*.env\n' > .gitignore \
      && ag282_env git add .gitignore \
      && ag282_env git -c core.hooksPath=/dev/null commit -q -m start ) \
    || AG282_BROKEN="$AG282_BROKEN|repo $1"
}
# ag282_in <repo> <command>... -- run it in that repository; AG282_OUT and AG282_ST
ag282_in() {
  local d="$AG282_HOME/src/$1"
  shift
  AG282_OUT=$( cd "$d" && ag282_env "$@" 2>&1 )
  AG282_ST=$?
}
# Put the work tree and the index back, keeping the ignored .env files.
ag282_reset() {  # ag282_reset <repo>
  ( cd "$AG282_HOME/src/$1" && ag282_env git reset -q --hard && ag282_env git clean -qfd ) >/dev/null 2>&1
}
# THE SHARED LEAK CHECK. Each word after the label is a value or a part of one,
# and none may be in what was printed, nor in any file the hook writes: every
# file of the settings folder but the settings themselves, which the owner
# writes, and the two programs, which the installer copies and whose text holds
# words such as localhost. Case is ignored, so a server name printed in another
# case is found.
ag282_leak() {  # ag282_leak <label> <secret>...
  local label=$1 secret bad=
  shift
  for secret in "$@"; do
    printf '%s' "$AG282_OUT" | grep -qiF -- "$secret" && bad="$bad output:$secret"
    if [ -d "$AG282_HOME/.agent-guards" ]; then
      grep -rqiF --exclude=settings.json --exclude=envcompare.py --exclude=envhook.py \
        -- "$secret" "$AG282_HOME/.agent-guards" \
        && bad="$bad file:$secret"
    fi
  done
  if [ -z "$bad" ]; then
    pass refuse '%s: the value is nowhere in the output or the hook'"'"'s files' "$label"
  else
    fail refuse '%s: the value is shown\n%s\n%s' "$label" "$bad" "$AG282_OUT"
  fi
}
# ag282_refused <label> <what the refusal names> <secret>... -- of the last ag282_in
ag282_refused() {
  local label=$1 names=$2
  shift 2
  if [ "$AG282_ST" != 0 ] && [[ $AG282_OUT == *'env guard: refused'* && $AG282_OUT == *"$names"* ]]; then
    pass refuse 'refused  %s' "$label"
  else
    fail refuse '%s\n         wanted a refusal naming |%s|, got exit=%s\n         it said |%s|' \
      "$label" "$names" "$AG282_ST" "$AG282_OUT"
  fi
  ag282_leak "$label" "$@"
}
ag282_passes() {  # ag282_passes <label> -- of the last ag282_in
  if [ "$AG282_ST" = 0 ] && [[ $AG282_OUT != *'env guard: refused'* ]]; then
    pass permit 'passes   %s' "$1"
  else
    fail permit '%s\n         wanted it to pass, got exit=%s\n         it said |%s|' \
      "$1" "$AG282_ST" "$AG282_OUT"
  fi
}

requirement AG-282.1 <<'REQ'
- text: A commit or a merge is refused when its added lines, a new path or its
  message hold a value from an `.env` file, and the refusal names the file, the
  line and the setting, never the value. Only added lines count: a commit that
  removes a value passes, so does an unchanged line in a renamed file, and in a
  merge a line counts when no parent has it.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.1'

ag282_machine one
ag282_repo app
printf 'API_TOKEN=tok-made-up-4f7a9c21\n' > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.1
tok 'the installer installs' 'exit 0' "exit $AG282_ST"
echo 'token = "tok-made-up-4f7a9c21"' > "$AG282_HOME/src/app/config.py"
ag282_in app git add config.py
ag282_in app git commit -q -m config
ag282_refused 'case 1: a whole value in an added line' 'config.py:1: API_TOKEN' tok-made-up-4f7a9c21
ag282_reset app
echo 'token = read_from_environment()' > "$AG282_HOME/src/app/config.py"
ag282_in app git add config.py
ag282_in app git commit -q -m config
ag282_passes 'a commit without any value'

# THE COMPARISON PROGRAM ON ITS OWN, as AG-284 will use it: text in on standard
# input, and three results. ag282_scan runs the installed copy.
ag282_scan() {  # ag282_scan <text> -- AG282_OUT and AG282_ST; run in src
  AG282_OUT=$(cd "$AG282_HOME/src" && printf '%s' "$1" \
    | ag282_env python3 -I -B "$AG282_HOME/.agent-guards/envcompare.py" scan 2>&1)
  AG282_ST=$?
}
# ag282_found <label> <setting> <text> [secret]... -- the text holds a value of
# the setting; the text itself is the secret when none is named.
ag282_found() {
  local label=$1 name=$2 text=$3
  shift 3
  [ $# -gt 0 ] || set -- "$text"
  ag282_scan "$text"
  if [ "$AG282_ST" = 10 ] && printf '%s\n' "$AG282_OUT" | grep -qE "^line [0-9]+: $name\$"; then
    pass refuse 'found    %s' "$label"
  else
    fail refuse '%s\n         wanted exit 10 and a line naming %s, got exit=%s\n         it said |%s|' \
      "$label" "$name" "$AG282_ST" "$AG282_OUT"
  fi
  ag282_leak "$label" "$@"
}
ag282_clean() {  # ag282_clean <label> <text> -- nothing of any value is in it
  ag282_scan "$2"
  if [ "$AG282_ST" = 0 ] && [ -z "$AG282_OUT" ]; then
    pass permit 'clean    %s' "$1"
  else
    fail permit '%s\n         wanted exit 0 and no output, got exit=%s\n         it said |%s|' \
      "$1" "$AG282_ST" "$AG282_OUT"
  fi
}

requirement AG-282.2 <<'REQ'
- text: An address is split into server, user, password and the project id
  inside a user name or server name, each compared on its own, as written and
  percent-decoded. A value is read for every address it holds, and for what
  stands under its keys and in its lists: the pairs of a connection string, the
  query of an address, the members of JSON, server names with or without a path.
  A value under a key is compared, except under a harmless key, or where it is
  plain words under a key that names no secret and no identity and below none
  that does; an item of a list likewise. A setting whose name says it is a user
  name is split as one, and after an `@` a user name holds a server. The first
  label of a server name is always a part; a later label only when it is a
  project id, so `pooler`, a region and the provider's domain pass; the labels
  of an IP address are not compared. Server names are compared without regard to
  case, everything else exactly. A module path, a class name, an image's name and tag and the
  armour lines of a key are no parts. An unquoted or double-quoted part that is
  only a variable reference is not compared.
  A key that is not written as a field's name is read as a value is. A project,
  a tenant, an organization and a passphrase are identities and secrets, and the
  items of a list under such a setting's name are compared, plain or not. What a
  value holds that is a value again is read as one however deep: JSON, base64,
  the default of a reference. So are the token behind `Bearer` and its like, and
  the halves of `name:secret` under a name that says users, keys or passwords.
  So is a data source name with no scheme: `user:password@tcp(server)`,
  `user:password@` with no server, and `user/password@server`.
  A handle in an address's path holds no password, and a reference with a
  default is a reference. Behind a slash, `user/password@server` needs a real
  server there.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.2'

ag282_machine parts
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
DATABASE_URL=postgresql://svc_made-up:Pw%40rd-Zq81@db-7-xx-north-1.pooler.example.invalid:5432/maindb
SUPA_URL=postgresql://postgres.qzjwkvmprojmadeup:s3cr3t-made-up@aws-0-xx-north-1.pooler.example.invalid:6543/postgres
DIRECT_URL=postgresql://owner-mu:own3r-made-up@db.zzprojidmadeup01.provider-mu.invalid/x
CODED_URL=postgresql://role.ab%63projcoded:c0ded-made-up@h.example.invalid/x
REDIS_HOST=cache-9-madeup.internal.example.invalid
QUEUE=queue-made-up.example.invalid:5672
BROKERS=kafka-a-madeup.example.invalid:9092,kafka-b-madeup.example.invalid:9092
TEMPLATE_URL=postgresql://${DB_USER}:${DB_PASSWORD}@${DB_HOST}/x
IP_URL=redis://:ip-pw-made-up@192.0.2.200:6379
BUILD=deploy-madeup@build-box-madeup.example.invalid
ASIDE=postgresql://u:sl/ash-made-up@late-host-madeup.example.invalid/x
QUERY_URL=jdbc:postgresql://jh.example.invalid/x?user=jdbc-user-mu&password=jdbc-pw-made-up
MONGO=mongodb://u:p@m1-host-madeup.example.invalid:27017,m2-host-madeup.example.invalid:27017/db
BROKER=broker-mu-host:9092
CONFIG_FILE=appconfig-made-up.yaml
PG_DSN=host=quokka-db7-mu.example.invalid port=5432 user=dsn-user-mu password=dsn-pw-made-up
ADO=Server=tcp:ado-host-madeup.example.invalid,1433;User Id=ado-user-mu;Pwd=ado pw made-up;
JDBC_MS=jdbc:sqlserver://ms-host-madeup.example.invalid;password=ms-pw-made-up
DB_PATHED=pathed-host-madeup.example.invalid:5432/app
REGISTRY=zebra-registry-mu.example.invalid/team/image
DB_USER=postgres.qzkv9made0up7x
ENCODED_LOGIN=postgresql://admin%40zebrawarehouse-mu:x-made-up-pw@h.example.invalid/x
AOAI=https://myres-made-up.openai.azure.com/
SHARE=https://acct9made.file.core.windows.net/share
SEARCH=https://find9made.search.windows.net
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.2
tok 'the installer installs over these addresses' 'exit 0' "exit $AG282_ST"
# Case 2 through git, once: only the server name out of an address.
echo 'host: db-7-xx-north-1.pooler.example.invalid' > "$AG282_HOME/src/app/probe.txt"
ag282_in app git add probe.txt
ag282_in app git commit -q -m probe
ag282_refused 'case 2: only the server name out of an address' 'probe.txt:1: DATABASE_URL' \
  db-7-xx-north-1 pooler.example.invalid Pw%40rd-Zq81 svc_made-up
ag282_reset app
ag282_found 'the server name in another case' DATABASE_URL 'DB-7-XX-NORTH-1.POOLER.EXAMPLE.INVALID'
ag282_found 'the first label alone, though it holds a region' DATABASE_URL 'see db-7-xx-north-1.' db-7-xx-north-1
ag282_found 'the user alone' DATABASE_URL 'svc_made-up'
ag282_clean 'the user in another case' 'SVC_MADE-UP'
ag282_found 'the password as written' DATABASE_URL 'Pw%40rd-Zq81'
ag282_found 'the password percent-decoded' DATABASE_URL 'Pw@rd-Zq81'
ag282_found 'the project id in a user name' SUPA_URL 'ref qzjwkvmprojmadeup here' qzjwkvmprojmadeup
ag282_found 'the project id in a server name' DIRECT_URL 'ref zzprojidmadeup01 here' zzprojidmadeup01
ag282_found 'the project id as written' CODED_URL 'ab%63projcoded'
ag282_found 'the project id percent-decoded' CODED_URL 'abcprojcoded'
ag282_found 'a setting that holds only a server name: its first label' REDIS_HOST 'cache-9-madeup'
ag282_found 'a server name with a port' QUEUE 'queue-made-up'
ag282_found 'the second of two servers in one setting' BROKERS 'kafka-b-madeup'
ag282_found 'the server of a user@server address' BUILD 'build-box-madeup'
ag282_found 'the user of a user@server address' BUILD 'deploy-madeup'
ag282_found 'a password holding a slash that was not encoded' ASIDE 'sl/ash-made-up'
ag282_found 'the server behind such a password' ASIDE 'late-host-madeup'
ag282_found 'the user in an address query' QUERY_URL 'jdbc-user-mu'
ag282_found 'the password in an address query' QUERY_URL 'jdbc-pw-made-up'
ag282_found 'the second server of an address' MONGO 'm2-host-madeup'
ag282_found 'a server of one label with a port' BROKER 'broker-mu-host'
ag282_clean 'a file name is no server name' 'appconfig-made-up'
ag282_found 'key=value: the server' PG_DSN 'quokka-db7-mu'
ag282_found 'key=value: the user' PG_DSN 'dsn-user-mu'
ag282_found 'key=value: the password' PG_DSN 'dsn-pw-made-up'
ag282_found 'key=value with semicolons: the server, its prefix and port apart' ADO 'ado-host-madeup'
ag282_found 'key=value with semicolons: a password holding spaces' ADO 'ado pw made-up'
ag282_found 'pairs after a scheme address: the server' JDBC_MS 'ms-host-madeup'
ag282_found 'pairs after a scheme address: the password' JDBC_MS 'ms-pw-made-up'
ag282_found 'a server with a port and a path, no scheme' DB_PATHED 'pathed-host-madeup'
ag282_found 'a server with a path alone' REGISTRY 'zebra-registry-mu'
ag282_found 'the project id in a setting that is a user name' DB_USER 'ref qzkv9made0up7x' qzkv9made0up7x
ag282_found 'a user name read as encoded, split after decoding' ENCODED_LOGIN 'zebrawarehouse-mu'
ag282_clean 'a provider'"'"'s own service labels' 'openai, file and search are words'
ag282_found 'an IP address whole' IP_URL '192.0.2.200'
ag282_clean 'the labels of an IP address' '192.168 and 100.200'
ag282_clean 'a bare region' 'xx-north-1'
ag282_clean 'the pooler label alone' 'the pooler'
ag282_clean 'the provider'"'"'s domain alone' 'example.invalid and provider-mu.invalid'
ag282_clean 'the default database and its name' 'postgres maindb 5432'
ag282_clean 'a part that is only a variable reference' 'set ${DB_PASSWORD} and ${DB_HOST}'

requirement AG-282.3 <<'REQ'
- text: A value or a part of 8 characters or more is found anywhere in the
  text, one of 4 to 7 only as a whole word, and one under 4 not at all.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.3'

ag282_machine lengths
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
LEN3=q7z
LEN4=m4kv
LEN7=p9rt2wx
LEN8=h5jn8bcd
PART3=amqp://u7k:w4pz@h7q.example.invalid
PART7=amqp://ab:r8s2t6v@cd.example.invalid
PART8=amqp://ef:k3m9n5q7@gh.example.invalid
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.3
tok 'the installer installs over short values' 'exit 0' "exit $AG282_ST"
ag282_clean 'length 3, alone' 'is q7z it'
ag282_found 'length 4, a whole word' LEN4 'is m4kv it' m4kv
ag282_clean 'length 4, inside a longer word' 'xm4kvx and m4kv_1'
ag282_found 'length 7, a whole word' LEN7 '(p9rt2wx)' p9rt2wx
ag282_clean 'length 7, inside a longer word' 'ap9rt2wxb'
ag282_found 'length 8, inside a longer word' LEN8 'xxh5jn8bcdyy' h5jn8bcd
ag282_clean 'a part of length 3' 'is u7k and h7q it'
ag282_found 'a part of length 4, a whole word' PART3 'is w4pz it' w4pz
ag282_clean 'a part of length 4, inside a longer word' 'aw4pzb'
ag282_found 'a part of length 7, a whole word' PART7 'r8s2t6v,' r8s2t6v
ag282_clean 'a part of length 7, inside a longer word' 'ar8s2t6vb'
ag282_found 'a part of length 8, inside a longer word' PART8 'ak3m9n5q7b' k3m9n5q7

requirement AG-282.4 <<'REQ'
- text: An exception is a setting named in the settings, with all its parts, or
  a generic value; both are written by the owner and none is built in. A value
  excepted under one setting is still refused when another setting that is not
  excepted holds it. A setting's name passes, whatever value stands inside it,
  and is shown. Text before an `=` is no name when it looks generated, or when
  it stands in a comment and is not written as environment names are: it
  passes nothing and is not shown, and the setting is named by its place.
  A key of a `.env` file written as JSON is a name only when written as
  environment names are, and so is a name from a file under a name the brief did
  not ask for.
- from: AG-282
- kind: defect-refusing
- status: active
REQ
shape_pin 'AG-282.4'

ag282_machine excepted
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
PUBLIC_URL=postgresql://public-user-mu:public-pw-made-up@public-host-mu.example.invalid/x
LOG_LEVEL=verbose-made-up
DEBUG=true
HOST=localhost
PORT=5432
PUBLIC_TOKEN=shared-value-made-up
PRIVATE_TOKEN=shared-value-made-up
SERVICE=billingsvc
billingsvc_TOKEN=b1ll-made-up
MODE=SERVICE_ACCOUNT_KEY
SERVICE_ACCOUNT_KEY=k3y-made-up
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.4
tok 'the installer installs over the excepted values' 'exit 0' "exit $AG282_ST"
ag282_found 'before any exception, a generic value is compared' HOST 'on localhost' localhost
cat > "$AG282_HOME/.agent-guards/settings.json" <<ENVFILE
{"folders": ["$AG282_HOME/src"],
 "except_names": ["PUBLIC_URL", "PUBLIC_TOKEN"],
 "except_values": ["true", "localhost", "5432"]}
ENVFILE
ag282_clean 'case 2 of the passes: an excepted setting, whole and in parts' \
  'public-host-mu public-pw-made-up public-user-mu postgresql://public-user-mu:public-pw-made-up@public-host-mu.example.invalid/x'
ag282_clean 'excepted generic values' 'DEBUG=true HOST=localhost PORT=5432'
ag282_found 'a value another setting holds, which is not excepted' PRIVATE_TOKEN \
  'shared-value-made-up'
ag282_clean 'case 1 of the passes: setting names, as in a README' \
  'Set PUBLIC_URL, LOG_LEVEL, PRIVATE_TOKEN and SERVICE_ACCOUNT_KEY in .env.'
ag282_clean 'a setting name that holds a value inside it' 'export billingsvc_TOKEN=...'
ag282_found 'that value outside the name' SERVICE 'billingsvc is up' billingsvc
ag282_found 'that value in a word that only begins with the name' SERVICE 'billingsvc_TOKENS' billingsvc

requirement AG-282.5 <<'REQ'
- text: A line of an `.env` file is read so that no value is missed. A
  commented-out setting counts, under its name; an ordinary comment is no
  setting and no error. `export NAME=value` is read as `NAME=value`; quotes are
  not part of a value and a quoted value may run over several lines, each line
  compared; after a space and outside quotes a `#` is read both as a comment and
  as part of the value, except that a `#` and a space where the value would
  start is a comment alone; a setting that occurs twice counts with both values.
  Where tools would end a value or a pair elsewhere -- at a separator, before the
  next key, where a shell ends a command -- every reading is compared, and so are
  the assignments after the first on an `export` line or behind a quoted value.
  A token that only ends in `=`, base64 by its letters and length, is compared
  itself and is no error.
  In a comment that stands where a value would, no word is a value; an address
  or a pair in it is read, and of a web address with no user only the query.
  A value is compared also as a tool would read it: with the escapes of a
  string, without the backslashes a shell takes away, percent-decoded, and with
  `$$` as `$`.
  Of the lines a tool reads out of an unquoted or single-quoted value, those
  that are plain words are no values, and so is a dotted JSON key of plain words.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.5'

ag282_machine lines
ag282_repo app
{
  printf '\xef\xbb\xbfFIRST=first-line-made-up\r\n'
  printf 'export ONLY_EXPORTED\r\n'
  cat <<'ENVFILE'
# An ordinary comment about nothing in particular.
  # OLD_URL=postgresql://old-user-mu:old-pw-made-up@old-host-madeup.example.invalid/x
#export OLDER="older-value-made-up"
# OLD_KEY="old-block-line-one
# old-block-line-two"
# NOTE_BLOCK="old settings below
# SWALLOWED=swallowed-made-up-value
# end of "
export EXPORTED=exported-made-up
SINGLE='single quoted made-up'
DOUBLE="double-quoted-made-up" # a note
BLOCK="block-line-one-made-up
  block-line-two-made-up
"
ESCAPED="escaped-first-mu\nescaped-second-mu"
HASHED=before-hash-made-up # after-hash
EMPTY=
SPACED = spaced-value-made-up
TWICE=twice-first-made-up
TWICE=twice-second-made-up
ENVFILE
} > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.5
tok 'the installer reads every one of these lines' 'exit 0' "exit $AG282_ST"
ag282_found 'after a byte order mark and before a carriage return' FIRST 'first-line-made-up'
ag282_clean 'an ordinary comment' 'An ordinary comment about nothing in particular.'
ag282_found 'a commented-out setting, whole' OLD_URL \
  'postgresql://old-user-mu:old-pw-made-up@old-host-madeup.example.invalid/x'
ag282_found 'a commented-out setting, its server' OLD_URL 'old-host-madeup'
ag282_found 'a commented-out setting, its password' OLD_URL 'old-pw-made-up'
ag282_found 'a commented-out, exported, quoted setting' OLDER 'older-value-made-up'
ag282_found 'a commented-out block, its second line' OLD_KEY 'old-block-line-two'
ag282_found 'a commented-out setting under an open quote' SWALLOWED 'swallowed-made-up-value'
ag282_found 'export' EXPORTED 'exported-made-up'
ag282_found 'single quotes' SINGLE 'single quoted made-up'
ag282_found 'double quotes, with a comment after them' DOUBLE '"double-quoted-made-up"' double-quoted-made-up
ag282_found 'a quoted value over several lines: the first' BLOCK 'block-line-one-made-up'
ag282_found 'a quoted value over several lines: the second' BLOCK 'block-line-two-made-up'
ag282_found 'a line written as an escape' ESCAPED 'escaped-second-mu'
ag282_found 'the same value as written' ESCAPED 'escaped-first-mu\nescaped-second-mu'
ag282_found 'an inline #: the value before it' HASHED 'before-hash-made-up'
ag282_found 'spaces around the =' SPACED 'spaced-value-made-up'
ag282_found 'a setting that occurs twice: the first' TWICE 'twice-first-made-up'
ag282_found 'a setting that occurs twice: the second' TWICE 'twice-second-made-up'
# Both readings of an inline # are compared, so the whole of it is one too.
printf 'WHOLE=ab # wholly-made-up\n' > "$AG282_HOME/src/app/.env"
ag282_found 'an inline #: the value with it' WHOLE 'x=ab # wholly-made-up' 'wholly-made-up'

# --- the commit and the merge ------------------------------------------------

AG282_TOKEN=tok-made-up-4f7a9c21
ag282_machine commits
ag282_repo app
printf 'API_TOKEN=%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.1
tok 'the installer installs for the commit checks' 'exit 0' "exit $AG282_ST"
ag282_write() {  # ag282_write <repo> <path> <line>... -- and stage it
  local repo=$1 file=$2
  shift 2
  ( cd "$AG282_HOME/src/$repo" && mkdir -p -- "$(dirname -- "$file")" && printf '%s\n' "$@" > "$file" \
      && ag282_env git add -- "$file" ) || AG282_BROKEN="$AG282_BROKEN|write $repo $file"
}
ag282_do() {  # ag282_do <repo> <git argument>... -- run git there without the hook
  ( cd "$AG282_HOME/src/$1" && shift && ag282_env git -c core.hooksPath=/dev/null "$@" ) >/dev/null 2>&1 \
    || AG282_BROKEN="$AG282_BROKEN|do $*"
}
ag282_fresh() {  # ag282_fresh -- app back to its first commit, on main
  ( cd "$AG282_HOME/src/app" \
      && ag282_env git -c core.hooksPath=/dev/null checkout -qf main \
      && ag282_env git reset -q --hard "$(ag282_env git rev-list --max-parents=0 main)" \
      && ag282_env git clean -qfd \
      && ag282_env git -c core.hooksPath=/dev/null for-each-ref --format='%(refname:short)' refs/heads \
         | grep -vx main | xargs -r env -i HOME="$AG282_HOME" PATH="$AG282_PATH" git branch -qD ) >/dev/null 2>&1
}

# Case 4: the message, and a path.
ag282_write app note.txt clean
ag282_in app git commit -q -m "rotate $AG282_TOKEN"
ag282_refused 'case 4: a value in the commit message' 'commit message, line 1: API_TOKEN' "$AG282_TOKEN"
ag282_in app git commit -q -m clean
ag282_passes 'the same staged change with a clean message'
ag282_fresh
ag282_write app "docs/$AG282_TOKEN.md" clean
ag282_in app git commit -q -m add
ag282_refused 'case 4: a value in a path' 'the path of a new file, <a path that holds a value>' "$AG282_TOKEN"
ag282_fresh
ag282_write app "docs/$AG282_TOKEN.md" "x=$AG282_TOKEN"
ag282_in app git commit -q -m add
ag282_refused 'a value in a file whose path holds one: the path is not shown' \
  '<a path that holds a value>:1: API_TOKEN' "$AG282_TOKEN"
ag282_fresh

# Case 3: only added lines count.
ag282_write app keys.py first "key = '$AG282_TOKEN'" last
ag282_do app commit -q -m leaked
ag282_write app keys.py first last
ag282_in app git commit -q -m 'take it out'
ag282_passes 'case 3 of the passes: a commit that only removes a value'
ag282_in app git reset -q --soft HEAD~1
ag282_in app env GIT_EDITOR=true git commit -q -v -e -m 'take it out'
ag282_passes 'case 3 of the passes: the same with git commit -v'
ag282_write app keys.py first last more
ag282_in app git commit -q -m more
ag282_passes 'a later change to the file'
ag282_fresh
ag282_write app keys.py first "key = '$AG282_TOKEN'" last
ag282_do app commit -q -m leaked
ag282_in app git mv keys.py moved.py
ag282_in app git commit -q -m rename
ag282_passes 'an unchanged line in a renamed file'
ag282_write app moved.py first "key = '$AG282_TOKEN'" last "again = '$AG282_TOKEN'"
ag282_in app git commit -q -m again
ag282_refused 'the value added a second time is an added line' 'moved.py:4: API_TOKEN' "$AG282_TOKEN"
ag282_fresh

# Before there is any commit.
ag282_env git init -q "$AG282_HOME/src/unborn"
ag282_write unborn first.txt "$AG282_TOKEN"
ag282_in unborn git commit -q -m first
ag282_refused 'the first commit of a repository' 'first.txt:1: API_TOKEN' "$AG282_TOKEN"

# Merges: a line counts when no parent has it.
ag282_do app checkout -qb side
ag282_write app side.txt "$AG282_TOKEN"
ag282_do app commit -q -m side
ag282_do app checkout -q main
ag282_write app main.txt main
ag282_do app commit -q -m main
ag282_in app git merge -q --no-ff -m merged side
ag282_passes 'a merge whose value one parent already has'
ag282_in app git reset -q --hard HEAD~1
ag282_in app git merge -q --no-ff --no-commit side
ag282_in app git commit -q -m merged
ag282_passes 'a merge commit made by hand, whose value one parent has'
ag282_in app git reset -q --hard HEAD~1
ag282_in app git merge -q --no-ff --no-commit side
ag282_write app evil.txt "$AG282_TOKEN"
ag282_in app git commit -q -m merged
ag282_refused 'a merge commit that adds what no parent has' 'evil.txt:1: API_TOKEN' "$AG282_TOKEN"
ag282_in app git merge --abort
ag282_in app git merge -q --no-ff -m "merge $AG282_TOKEN" side
ag282_refused 'a value in the message of a merge' 'commit message, line 1: API_TOKEN' "$AG282_TOKEN"
ag282_in app git merge --abort
ag282_fresh
# What git merge writes itself, seen by pre-merge-commit: a merge driver that
# puts a value where neither side has one.
ag282_write app .gitattributes '*.drv merge=leak'
ag282_write app x.drv base
ag282_do app commit -q -m base
ag282_do app checkout -qb side
ag282_write app x.drv side
ag282_do app commit -q -m side
ag282_do app checkout -q main
ag282_write app x.drv main
ag282_do app commit -q -m main
( cd "$AG282_HOME/src/app" && ag282_env git config merge.leak.driver "printf '$AG282_TOKEN\\n' > %A" )
ag282_in app git merge -q --no-ff -m driven side
ag282_refused 'a line git merge made that no parent has' 'x.drv:1: API_TOKEN' "$AG282_TOKEN"
ag282_in app git merge --abort
( cd "$AG282_HOME/src/app" && ag282_env git config --unset merge.leak.driver )
ag282_fresh

requirement AG-282.6 <<'REQ'
- text: What is compared is the staged content, whatever the work tree holds,
  and a repository's attributes or diff settings hide no file, binary files
  included.
  Nor does `GIT_DIFF_OPTS` in the environment.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.6'
req AG-282.6
ag282_write app staged.txt "$AG282_TOKEN"
printf 'clean\n' > "$AG282_HOME/src/app/staged.txt"
ag282_in app git commit -q -m staged
ag282_refused 'the staged content, not the work tree'"'"'s' 'staged.txt:1: API_TOKEN' "$AG282_TOKEN"
ag282_fresh
ag282_write app staged.txt clean
printf '%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/staged.txt"
ag282_in app git commit -q -m staged
ag282_passes 'a value only in the work tree'
ag282_fresh
printf 'a\0b %s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/blob.bin"
ag282_in app git add blob.bin
ag282_in app git commit -q -m binary
ag282_refused 'a binary file' 'blob.bin:1: API_TOKEN' "$AG282_TOKEN"
ag282_fresh
ag282_write app .gitattributes '*.sec binary' '*.hid diff=hide'
ag282_write app a.sec "$AG282_TOKEN"
ag282_in app git commit -q -m attributes
ag282_refused 'a file the attributes call binary' 'a.sec:1: API_TOKEN' "$AG282_TOKEN"
( cd "$AG282_HOME/src/app" && ag282_env git config diff.hide.textconv true \
    && ag282_env git config diff.hide.command true )
ag282_in app git rm -q --cached -f a.sec
ag282_write app b.hid "$AG282_TOKEN"
ag282_in app git commit -q -m textconv
ag282_refused 'a file a text conversion and an external diff would empty' 'b.hid:1: API_TOKEN' "$AG282_TOKEN"
( cd "$AG282_HOME/src/app" && ag282_env git config --unset diff.hide.textconv \
    && ag282_env git config --unset diff.hide.command )
ag282_fresh

printf 'x = %s\n' "$AG282_TOKEN" | iconv -f UTF-8 -t UTF-16 > "$AG282_HOME/src/app/wide.txt"
ag282_in app git add wide.txt
ag282_in app git commit -q -m wide
ag282_refused 'a UTF-16 file' 'wide.txt:' "$AG282_TOKEN"
ag282_fresh

requirement AG-282.7 <<'REQ'
- text: The message is compared as git will store it. A line git keeps counts,
  a `#` line given with `-m` among them; a comment line git strips and what
  `git commit -v` puts below its scissors line do not.
  So does a submodule's log that opens the diff under `diff.submodule=log`.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.7'
req AG-282.7
ag282_write app n.txt clean
ag282_in app git commit -q -m "# $AG282_TOKEN"
ag282_refused 'a # line that git keeps' 'commit message, line 1: API_TOKEN' "$AG282_TOKEN"
# The editor's template names the branch, in a comment git strips.
ag282_do app checkout -qb "$AG282_TOKEN"
ag282_in app env GIT_EDITOR=true git commit -q -e -m clean
ag282_passes 'a comment line git strips'
ag282_do app checkout -q main
( cd "$AG282_HOME/src/app" && ag282_env git config commit.cleanup strip )
ag282_write app n.txt stripped
ag282_in app git commit -q -m clean -m "# $AG282_TOKEN"
ag282_passes 'a # line that commit.cleanup=strip takes out'
( cd "$AG282_HOME/src/app" && ag282_env git config commit.cleanup verbatim )
ag282_write app n.txt verbatim
ag282_in app env "GIT_EDITOR=sed -i '1a # $AG282_TOKEN'" git commit -q -e -m clean
ag282_refused 'a comment line that commit.cleanup=verbatim keeps' 'commit message, line 2: API_TOKEN' \
  "$AG282_TOKEN"
( cd "$AG282_HOME/src/app" && ag282_env git config --unset commit.cleanup \
    && ag282_env git config core.commentChar ';' )
ag282_write app n.txt semicolon
ag282_in app env "GIT_EDITOR=sed -i '1a ; $AG282_TOKEN'" git commit -q -e -m clean
ag282_passes 'a line of the comment character core.commentChar names'
ag282_write app n.txt hash
ag282_in app env "GIT_EDITOR=sed -i '1a # $AG282_TOKEN'" git commit -q -e -m clean
ag282_refused 'a # line where the comment character is another' 'commit message, line 2: API_TOKEN' \
  "$AG282_TOKEN"
( cd "$AG282_HOME/src/app" && ag282_env git config --unset core.commentChar )
ag282_write app n.txt whitespace
ag282_in app env "GIT_EDITOR=sed -i '1a # $AG282_TOKEN'" git commit -q --cleanup=whitespace -e -m clean
ag282_refused 'a comment line that --cleanup=whitespace keeps' 'commit message, line 2: API_TOKEN' \
  "$AG282_TOKEN"
ag282_fresh
( cd "$AG282_HOME/src/app" && ag282_env git config core.commentChar auto )
ag282_write app gone.txt "$AG282_TOKEN" kept
ag282_do app commit -q -m leaked
ag282_write app gone.txt kept
ag282_in app env GIT_EDITOR=true git commit -q -v -e -m 'take it out'
ag282_passes 'commit -v where git chooses the comment character'
( cd "$AG282_HOME/src/app" && ag282_env git config --unset core.commentChar )
ag282_fresh
ag282_write app n.txt third
ag282_in app env "GIT_EDITOR=sed -i '1a # ------------------------ >8 ------------------------\\n$AG282_TOKEN'" \
  git commit -q -e -m clean
ag282_refused 'text below a scissors line the writer typed' 'commit message, line 3: API_TOKEN' "$AG282_TOKEN"
ag282_fresh

# --- the push ----------------------------------------------------------------

requirement AG-282.8 <<'REQ'
- text: A push is refused when a commit about to leave that the remote does not
  have holds a value, in its added lines, paths, message or headers, however the
  commit was made, or when an annotated tag's message or the name of a pushed
  ref does. A merge at the edge of a shallow clone is compared whole. A push
  that only deletes passes, and so does one of a commit that removes a value the
  remote already has. What was fetched is not taken as what the remote has when
  it is pushed to another address.
  A remote-tracking ref counts as the remote's only when its fetches write it
  and no other remote's do, whatever the remotes are called.
  The tagger of a tag a merge carries in its header is left out, as a tag's is.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.8'

ag282_machine pushes
ag282_repo app
printf 'API_TOKEN=%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.8
tok 'the installer installs for the push checks' 'exit 0' "exit $AG282_ST"
ag282_env git init -q --bare "$AG282_HOME/remote.git"
ag282_in app git remote add origin "$AG282_HOME/remote.git"
ag282_in app git push -q origin main
ag282_passes 'a clean first push, whole history'
ag282_branch() {  # ag282_branch <name> -- a new branch of app at the remote's main
  ( cd "$AG282_HOME/src/app" && ag282_env git -c core.hooksPath=/dev/null checkout -qf -B "$1" origin/main \
      && ag282_env git clean -qfd ) >/dev/null 2>&1 || AG282_BROKEN="$AG282_BROKEN|branch $1"
}
ag282_from_start() {  # ag282_from_start <name> -- a new branch of app at its first commit
  ag282_do app checkout -qf -B "$1" "$(cd "$AG282_HOME/src/app" && ag282_env git rev-list --max-parents=0 HEAD)"
}
ag282_parents() {  # ag282_parents -- how many parents app's commit has
  ( cd "$AG282_HOME/src/app" && ag282_env git log -1 --format=%P | wc -w )
}
ag282_commit() {  # ag282_commit <path> <line> [message] -- in app, around the hook
  ag282_write app "$1" "$2"
  ag282_do app commit -q --no-verify -m "${3:-work}"
}
# A push the fixtures make to have something on a remote. One that fails leaves
# the check after it passing over nothing, so it is recorded like any other.
ag282_around() {  # ag282_around <remote> <refspec>... -- push from app, past the hook
  ag282_in app git push -q --no-verify "$@"
  [ "$AG282_ST" = 0 ] || AG282_BROKEN="$AG282_BROKEN|push $*"
}
ag282_head() {  # ag282_head -- app's commit, as short as a refusal names it
  ( cd "$AG282_HOME/src/app" && ag282_env git rev-parse HEAD | cut -c1-9 )
}

ag282_branch noverify
ag282_commit a.txt "$AG282_TOKEN"
ag282_in app git push -q origin noverify
ag282_refused 'case 6: a commit made with --no-verify' "commit $(ag282_head): a.txt:1: API_TOKEN" "$AG282_TOKEN"

ag282_branch removed
ag282_commit a.txt "$AG282_TOKEN"
AG282_LEAKED=$(ag282_head)
ag282_commit a.txt gone
ag282_in app git push -q origin removed
ag282_refused 'case 6: a value a later commit in the same push removes' \
  "commit $AG282_LEAKED: a.txt:1: API_TOKEN" "$AG282_TOKEN"

ag282_branch picked
ag282_in app git cherry-pick "$AG282_LEAKED"
ag282_passes 'cherry-pick is checked at the push, not as it commits'
ag282_in app git push -q origin picked
ag282_refused 'case 6: a commit made by cherry-pick' 'a.txt:1: API_TOKEN' "$AG282_TOKEN"

( cd "$AG282_HOME/src/app" && ag282_env git format-patch -q -1 "$AG282_LEAKED" -o "$AG282_HOME/patches" )
ag282_branch applied
ag282_in app git am -q "$AG282_HOME"/patches/0001-work.patch
ag282_passes 'am is checked at the push'
ag282_in app git push -q origin applied
ag282_refused 'case 6: a commit made by am' 'a.txt:1: API_TOKEN' "$AG282_TOKEN"

ag282_branch rebased
ag282_commit r.txt "$AG282_TOKEN"
ag282_branch ahead
ag282_commit ahead.txt clean
ag282_in app git push -q origin ahead:main
ag282_passes 'a clean push that moves main'
ag282_do app checkout -q rebased
AG282_UNREBASED=$(ag282_head)
ag282_in app git rebase -q origin/main rebased
ag282_passes 'rebase is checked at the push'
tok 'and it made a new commit' 'new' "$([ "$(ag282_head)" != "$AG282_UNREBASED" ] && echo new || echo same)"
ag282_in app git push -q origin rebased
ag282_refused 'case 6: a commit made by rebase' 'r.txt:1: API_TOKEN' "$AG282_TOKEN"

# The remote already has the value: taken out it passes, put back by revert not.
ag282_branch history
ag282_commit h.txt "$AG282_TOKEN"
ag282_around origin history:main
ag282_write app h.txt gone
ag282_in app git commit -q -m 'take it out'
ag282_in app git push -q origin history:main
ag282_passes 'case 3 of the passes: a removal, pushed when the remote has what added the value'
ag282_in app git revert --no-edit HEAD
ag282_passes 'revert is checked at the push'
ag282_in app git push -q origin history
ag282_refused 'case 6: a commit made by revert' 'h.txt:1: API_TOKEN' "$AG282_TOKEN"

ag282_branch message
ag282_commit m.txt clean "about $AG282_TOKEN"
ag282_in app git push -q origin message
ag282_refused 'case 4 at the push: a commit message' "commit $(ag282_head) message, line 1: API_TOKEN" \
  "$AG282_TOKEN"

ag282_branch pathed
ag282_commit "$AG282_TOKEN/p.txt" clean
ag282_in app git push -q origin pathed
ag282_refused 'case 4 at the push: a path' 'the path of a new file, <a path that holds a value>' "$AG282_TOKEN"

ag282_branch tagged
ag282_do app tag -a v1 -m "release $AG282_TOKEN"
ag282_in app git push -q origin v1
ag282_refused 'the message of an annotated tag' 'message, line 1: API_TOKEN' "$AG282_TOKEN"

ag282_branch named
ag282_in app git push -q origin "named:feature/$AG282_TOKEN"
ag282_refused 'the name of a pushed branch' 'the name of a pushed branch: API_TOKEN' "$AG282_TOKEN"
ag282_do app tag "$AG282_TOKEN"
ag282_in app git push -q origin "$AG282_TOKEN"
ag282_refused 'the name of a pushed tag' 'the name of a pushed tag: API_TOKEN' "$AG282_TOKEN"

# A tag need not point at a commit.
( cd "$AG282_HOME/src/app" && printf '%s\n' "$AG282_TOKEN" > loose.txt \
    && ag282_env git tag a-blob "$(ag282_env git hash-object -w loose.txt)" \
    && ag282_env git add loose.txt && ag282_env git tag a-tree "$(ag282_env git write-tree)" ) >/dev/null 2>&1
ag282_in app git push -q origin a-blob
ag282_refused 'a tag of a file' 'pushed file ' "$AG282_TOKEN"
ag282_in app git push -q origin a-tree
ag282_refused 'a tag of a tree' 'pushed tree: loose.txt:1: API_TOKEN' "$AG282_TOKEN"

# A merge in the push: what only a parent the remote has holds, passes.
ag282_branch holds
ag282_commit held.txt "$AG282_TOKEN"
ag282_around origin holds
ag282_from_start merging
ag282_commit side.txt side
ag282_in app git merge -q --no-ff -m merged origin/holds
ag282_passes 'a merge of what the remote has'
tok 'and it is a merge commit' '2' "$(ag282_parents)"
ag282_in app git push -q origin merging
ag282_passes 'and its push'
ag282_branch evil
ag282_commit e.txt side
ag282_do app merge -q --no-ff --no-commit origin/holds
ag282_write app sneaked.txt "$AG282_TOKEN"
ag282_do app commit -q --no-verify -m merged
tok 'the commit that adds a line of its own is a merge commit' '2' "$(ag282_parents)"
ag282_in app git push -q origin evil
ag282_refused 'a pushed merge that adds what no parent has' 'sneaked.txt:1: API_TOKEN' "$AG282_TOKEN"

# Taking one side whole differs from it in nothing, so nothing is new.
ag282_branch leaky
ag282_commit kept.txt "$AG282_TOKEN"
ag282_around origin leaky
( cd "$AG282_HOME/src/app" \
    && ag282_env git -c core.hooksPath=/dev/null checkout -qf -b aside "$(ag282_env git rev-list --max-parents=0 HEAD)" ) >/dev/null 2>&1
ag282_commit aside.txt clean
ag282_do app checkout -qb ours origin/leaky
ag282_in app git merge -q --no-ff -s ours -m kept aside
tok 'the merge that keeps one side is a merge commit' '2' \
  "$(ag282_parents)"
ag282_in app git push -q origin ours
ag282_passes 'a merge that differs from one parent in nothing'

# What was fetched from one address says nothing about what another one holds.
ag282_env git init -q --bare "$AG282_HOME/second.git"
( cd "$AG282_HOME/src/app" && ag282_env git config remote.origin.pushurl "$AG282_HOME/second.git" )
ag282_in app git push -q origin leaky:refs/heads/moved
ag282_refused 'a push address that is not the fetch address' 'kept.txt:1: API_TOKEN' "$AG282_TOKEN"
( cd "$AG282_HOME/src/app" && ag282_env git config --unset remote.origin.pushurl )

# git reads a replaced commit as its replacement; the push sends the original.
ag282_branch swapped
ag282_commit s.txt "$AG282_TOKEN"
AG282_REAL=$(cd "$AG282_HOME/src/app" && ag282_env git rev-parse HEAD)
ag282_branch stand-in
ag282_commit s.txt clean
ag282_do app replace "$AG282_REAL" stand-in
ag282_in app git push -q origin "$AG282_REAL:refs/heads/swapped"
ag282_refused 'a replace ref hides nothing' 's.txt:1: API_TOKEN' "$AG282_TOKEN"
ag282_do app replace -d "$AG282_REAL"

# Deleting passes, whatever the name; pushing to a URL is checked the same way.
ag282_around origin "main:refs/heads/$AG282_TOKEN"
ag282_in app git push -q origin ":$AG282_TOKEN"
ag282_passes 'a push that only deletes'
ag282_branch urlold
ag282_in app git push -q "$AG282_HOME/remote.git" urlold
ag282_refused 'a new branch pushed to a URL: nothing says what is there, so all of it is checked' \
  'h.txt:1: API_TOKEN' "$AG282_TOKEN"
( cd "$AG282_HOME/src/app" \
    && ag282_env git -c core.hooksPath=/dev/null checkout -qf -B byurl "$(ag282_env git rev-list --max-parents=0 HEAD)" ) >/dev/null 2>&1
ag282_commit u.txt clean
ag282_in app git push -q "$AG282_HOME/remote.git" byurl
ag282_passes 'a clean push to a URL'
ag282_commit u.txt "$AG282_TOKEN"
ag282_in app git push -q "$AG282_HOME/remote.git" byurl
ag282_refused 'a push to a URL is checked' 'u.txt:1: API_TOKEN' "$AG282_TOKEN"

# --- which files are compared --------------------------------------------------

requirement AG-282.9 <<'REQ'
- text: The values of every `.env`, `.env.*` and `*.env` file of the configured
  folders, those reached through a link among them, are compared, whichever
  repository is committed to, but not those of `.env.example`, of an editor's
  swap, undo or lock file, of an encrypted one, of a file or a folder above it
  that the owner excludes, or of git's own refs and logs; a folder of such a name
  is no file, and a link that leads to itself stops nothing. The files of the
  repository being committed to, in all its work trees, a submodule's among
  them, are looked up at every check. The rest come from a stored list of paths,
  refreshed without making a check wait, so a new file in another repository
  counts after the next refresh.
  So are `.env_NAME` and `.env-NAME`, an editor's copy `name~` or `#name#` of
  any of these, and a file written as a JSON object; not `.env_example` or
  `.env-example`, nor a program or document under `.env_` or `.env-`. A work
  tree inside another is searched once.
  A file is named as an `.env` file when `.env` stands in its name with
  something before it, after it or both; under a name other than `.env`,
  `.env.NAME` and `NAME.env` a program or a document is not read. Links in the
  repository committed to are followed too.
  A file under a name other than `.env`, `.env.NAME` and `NAME.env` that cannot
  be read as an `.env` file is left out, and the trial run lists it.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.9'

ag282_machine files
ag282_repo app
ag282_repo other
ag282_repo left
printf 'OTHER_TOKEN=other-made-up-token\n' > "$AG282_HOME/src/other/.env"
printf 'ADMIN_TOKEN=admin-made-up-token\n' > "$AG282_HOME/src/other/.env.admin"
printf 'PROD_TOKEN=prod-made-up-token\n' > "$AG282_HOME/src/other/prod.env"
printf 'EXAMPLE_TOKEN=example-made-up-token\n' > "$AG282_HOME/src/other/.env.example"
printf 'LEFT_TOKEN=left-made-up-token\n' > "$AG282_HOME/src/left/.env"
mkdir -p "$AG282_HOME/faraway"
printf 'FAR_TOKEN=far-made-up-token\n' > "$AG282_HOME/faraway/.env"
ln -s "$AG282_HOME/faraway" "$AG282_HOME/src/linked"
ln -s "$AG282_HOME/faraway" "$AG282_HOME/faraway/again"
mkdir -p "$AG282_HOME/src/other/vendored/pkg"
printf 'VENDOR_TOKEN=vendor-made-up-token\n' > "$AG282_HOME/src/other/vendored/pkg/.env"
mkdir -p "$AG282_HOME/src/other/venv/.env/bin"
printf 'VENV_TOKEN=venv-made-up-token\n' > "$AG282_HOME/src/other/venv/.env/bin/notes.txt"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --exclude "$AG282_HOME/src/left" \
  --exclude '*/vendored/*' --apply); AG282_ST=$?
req AG-282.9
tok 'the installer installs over several repositories' 'exit 0' "exit $AG282_ST"
tok 'the stored list holds the paths of the files and nothing else' \
  '{"files":["<src>/linked/.env","<src>/other/.env","<src>/other/.env.admin","<src>/other/prod.env"]}' \
  "$(tr -d ' \n' < "$AG282_HOME/.agent-guards/files.json" | sed "s|$AG282_HOME/src|<src>|g")"
ag282_write app a.txt 'x = other-made-up-token'
ag282_in app git commit -q -m a
ag282_refused 'case 3: a value only in another repository'"'"'s .env' 'a.txt:1: OTHER_TOKEN' other-made-up-token
ag282_fresh
ag282_found 'a folder reached through a link' FAR_TOKEN 'far-made-up-token'
ag282_found '.env.admin counts' ADMIN_TOKEN 'admin-made-up-token'
ag282_found '*.env counts' PROD_TOKEN 'prod-made-up-token'
ag282_clean '.env.example does not' 'example-made-up-token'
ag282_clean 'a folder the owner excludes' 'left-made-up-token'
ag282_clean 'what a pattern of the owner excludes' 'vendor-made-up-token'
ag282_clean 'what is inside a folder named .env is no .env file' 'venv-made-up-token'
mkdir -p "$AG282_HOME/a-folder"
ln -s "$AG282_HOME/a-folder" "$AG282_HOME/src/app/linked.env"
ag282_write app a.txt clean
ag282_in app git commit -q -m linked
ag282_passes 'a link to a folder with such a name'
ag282_fresh

# A file the list has not met: fresh in this repository, later elsewhere.
printf 'LATE_TOKEN=late-made-up-token\n' > "$AG282_HOME/src/app/late.env"
ag282_write app a.txt 'late-made-up-token'
ag282_in app git commit -q -m late
ag282_refused 'a new file of the repository committed to' 'a.txt:1: LATE_TOKEN' late-made-up-token
ag282_fresh
rm -f "$AG282_HOME/src/app/late.env"
ag282_in app git worktree add -q "$AG282_HOME/elsewhere" -b elsewhere
printf 'TREE_TOKEN=tree-made-up-token\n' > "$AG282_HOME/elsewhere/.env"
ag282_write app a.txt 'tree-made-up-token'
ag282_in app git commit -q -m tree
ag282_refused 'a new file in another work tree of it, outside the folders' 'a.txt:1: TREE_TOKEN' \
  tree-made-up-token
ag282_fresh
ag282_in app git worktree remove -f "$AG282_HOME/elsewhere"
# A refresh that takes long: the commit does not wait for it.
ag282_await() {  # ag282_await <command>... -- until it succeeds, or ten seconds
  local i
  for i in $(seq 100); do
    "$@" >/dev/null 2>&1 && return 0
    sleep 0.1
  done
  return 1
}
# A refresh a refusal started may not have begun yet, so the test waits for it.
ag282_settled() {  # ag282_settled -- no refresh is left running
  sleep 1
  ag282_await test ! -e "$AG282_HOME/.agent-guards/refresh.running"
}
ag282_refreshed() {  # the list was written after $1, and no refresh runs
  [ "$AG282_HOME/.agent-guards/files.json" -nt "$1" ] && [ ! -e "$AG282_HOME/.agent-guards/refresh.running" ]
}
sed -i 's/^def refresh(guard_dir):$/&\n    time.sleep(6)/' "$AG282_HOME/.agent-guards/envcompare.py"
printf 'NEW_TOKEN=newer-made-up-token\n' > "$AG282_HOME/src/other/new.env"
touch -d '2000-01-01' "$AG282_HOME/.agent-guards/files.json"
ag282_write app a.txt 'newer-made-up-token'
AG282_BEFORE=$SECONDS
ag282_in app git commit -q -m early
ag282_passes 'a new file in another repository, before the list is refreshed'
tok 'and the commit did not wait for the refresh' 'no wait' \
  "$([ $((SECONDS - AG282_BEFORE)) -lt 5 ] && echo 'no wait' || echo "waited $((SECONDS - AG282_BEFORE)) s")"
ag282_await ag282_refreshed "$AG282_HOME/src/other/new.env"
ag282_write app b.txt 'newer-made-up-token'
ag282_in app git commit -q -m later
ag282_refused 'the same file, after the refresh the commit started' 'b.txt:1: NEW_TOKEN' newer-made-up-token
ag282_fresh

# --- refusing what cannot be checked --------------------------------------------

requirement AG-282.10 <<'REQ'
- text: A check refuses when it cannot check: an `.env` file that is not a
  regular file or cannot be read or parsed, named with its line and not its
  content and without hanging; a configured folder that is missing; settings
  that are missing or broken; a missing comparison program or Python; a stored
  list that is missing or broken; a refresh that failed, did not finish, was
  asked for and did not come, or cannot be asked for because the settings folder
  cannot be written; a push whose input cannot be read; any unexpected error. A
  listed file that is gone, in a folder that is there, is named in a notice and
  refuses nothing.
  A refresh asked for long ago refuses nothing while one is running.
  What is reached only through a link that leaves the work tree, and cannot be
  read, is named in a notice and refuses nothing.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.10'

ag282_machine cannot
ag282_repo app
ag282_repo other
printf 'OTHER_TOKEN=other-made-up-token\n' > "$AG282_HOME/src/other/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.10
tok 'the installer installs for the refusals' 'exit 0' "exit $AG282_ST"
AG282_GUARD="$AG282_HOME/.agent-guards"
ag282_write app a.txt clean
ag282_tries() {  # a commit of the clean staged file, and the branch left as it was
  ag282_in app timeout 60 git commit -q -m clean
  if [ "$AG282_ST" = 0 ]; then
    ag282_do app reset -q --soft HEAD~1
  fi
}
printf 'OK=1\nnot a setting other-made-up-token\n' > "$AG282_HOME/src/app/broken.env"
ag282_tries
ag282_refused 'case 7: a file that cannot be parsed, by its line' 'src/app/broken.env, line 2' \
  other-made-up-token 'not a setting'
printf 'A="never closed\nB=other-made-up-token\n' > "$AG282_HOME/src/app/broken.env"
ag282_tries
ag282_refused 'a quoted value that is never closed' 'src/app/broken.env, line 1' other-made-up-token
printf 'A="x" y\n' > "$AG282_HOME/src/app/broken.env"
ag282_tries
ag282_refused 'text after a closing quote' 'src/app/broken.env, line 1'
printf 'A=1\nB=a\0b\n' > "$AG282_HOME/src/app/broken.env"
ag282_tries
ag282_refused 'a file with a NUL byte' 'src/app/broken.env, line 2'
rm -f "$AG282_HOME/src/app/broken.env"
mkfifo "$AG282_HOME/src/app/fifo.env"
ag282_tries
ag282_refused 'a pipe with such a name, and no wait for it' 'not a regular file'
rm -f "$AG282_HOME/src/app/fifo.env"
ln -s /nowhere/made-up "$AG282_HOME/src/app/link.env"
ag282_tries
ag282_refused 'a link that leads nowhere' 'a link that leads nowhere'
rm -f "$AG282_HOME/src/app/link.env"
if [ "$(id -u)" != 0 ]; then
  chmod 000 "$AG282_HOME/src/other/.env"
  ag282_tries
  ag282_refused 'case 7: a configured file that cannot be read' 'cannot be read: ' other-made-up-token
  chmod 600 "$AG282_HOME/src/other/.env"
  mkdir -p "$AG282_HOME/src/app/closed"
  chmod 000 "$AG282_HOME/src/app/closed"
  ag282_tries
  ag282_refused 'a folder of this repository that cannot be searched' 'a folder cannot be searched: '
  mkdir -p "$AG282_HOME/sealed/inner"
  ln -s "$AG282_HOME/sealed/inner" "$AG282_HOME/src/way-in"
  chmod 000 "$AG282_HOME/sealed"
  ag282_env touch -d '2000-01-01' "$AG282_HOME/.agent-guards/files.json"
  ag282_scan 'clean'
  ag282_await test -e "$AG282_HOME/.agent-guards/refresh.failed"
  holds 'a link into a folder that cannot be entered is named, not passed over' \
    "$(cat "$AG282_HOME/.agent-guards/refresh.failed" 2>/dev/null)" "src/way-in"
  chmod 700 "$AG282_HOME/sealed"
  rm "$AG282_HOME/src/way-in"
  chmod 700 "$AG282_HOME/src/app/closed"
  # A commit that is refused for the failed refresh starts the next one.
  ag282_tries
  ag282_await test ! -e "$AG282_HOME/.agent-guards/refresh.failed"
  rmdir "$AG282_HOME/src/app/closed"
fi
ag282_tries
ag282_passes 'with all of it put right'

# A listed file that is gone is a notice.
mv "$AG282_HOME/src/other/.env" "$AG282_HOME/kept.env"
ag282_tries
ag282_passes 'a listed file that is no longer there'
holds 'and it is named in a notice' "$AG282_OUT" 'a listed .env file is no longer there: '
mv "$AG282_HOME/kept.env" "$AG282_HOME/src/other/.env"

mv "$AG282_HOME/src" "$AG282_HOME/moved"
AG282_OUT=$(cd "$AG282_HOME/moved/app" && ag282_env git commit -q -m clean 2>&1); AG282_ST=$?
ag282_refused 'case 7: a configured folder that is missing' 'a configured folder is missing: '
mv "$AG282_HOME/moved" "$AG282_HOME/src"

cp "$AG282_GUARD/settings.json" "$AG282_HOME/settings.kept"
ag282_settings() {  # ag282_settings <content> <label> <what the refusal names>
  printf '%s\n' "$1" > "$AG282_GUARD/settings.json"
  ag282_tries
  ag282_refused "$2" "$3"
  cp "$AG282_HOME/settings.kept" "$AG282_GUARD/settings.json"
}
ag282_settings '{"folders": [' 'settings that are not JSON' 'the settings are not JSON'
ag282_settings '{"folders": []}' 'settings that name no folder' 'name no folder'
ag282_settings '{"folders": ["src"]}' 'a folder that is not an absolute path' 'not an absolute path'
ag282_settings "{\"folders\": [\"$AG282_HOME/src\"], \"except_name\": []}" 'a key that is misspelt' \
  'unknown key, except_name'
ag282_settings "{\"folders\": [\"$AG282_HOME/src\"], \"except_names\": \"X\"}" 'a list that is none' \
  'except_names is not a list of strings'
mv "$AG282_GUARD/settings.json" "$AG282_HOME/settings.gone"
ag282_tries
ag282_refused 'settings that are missing' 'the settings are missing'
mv "$AG282_HOME/settings.gone" "$AG282_GUARD/settings.json"

ag282_without() {  # ag282_without <file of the settings folder> <label> <what the refusal names>
  mv "$AG282_GUARD/$1" "$AG282_HOME/held"
  ag282_tries
  ag282_refused "$2" "$3"
  mv "$AG282_HOME/held" "$AG282_GUARD/$1"
}
ag282_without envcompare.py 'the comparison program is missing' 'the comparison program is not there'
ag282_without envhook.py 'the git side of it is missing' 'the comparison program is not there'
ag282_without python 'the record of the Python is missing' 'the Python it was installed with is not there'
cp "$AG282_GUARD/python" "$AG282_HOME/python.kept"
echo /nowhere/python3 > "$AG282_GUARD/python"
ag282_tries
ag282_refused 'the Python it names is gone' 'the Python it was installed with is not there'
cp "$AG282_HOME/python.kept" "$AG282_GUARD/python"
ag282_without files.json 'the stored list is missing' 'the stored list of .env files is missing'
ag282_settled
printf '{"files": 3}\n' > "$AG282_GUARD/files.json"
ag282_tries
ag282_refused 'the stored list is broken' 'the stored list of .env files is broken'
ag282_settled
rm -f "$AG282_GUARD/files.json"
ag282_tries
ag282_await test -e "$AG282_GUARD/files.json"
ag282_tries
ag282_passes 'a missing list is rebuilt behind the refusal it causes'

# A refresh that failed, or died, refuses the next check.
if [ "$(id -u)" != 0 ]; then
  mkdir -p "$AG282_HOME/src/other/closed"
  chmod 000 "$AG282_HOME/src/other/closed"
  ag282_settled
  touch -d '2000-01-01' "$AG282_GUARD/files.json"
  ag282_scan 'clean'
  tok 'the check that starts a refresh that will fail passes' 'exit 0' "exit $AG282_ST"
  ag282_await test -e "$AG282_GUARD/refresh.failed"
  ag282_tries
  ag282_refused 'a refresh that failed' 'the last refresh of the stored list failed (a folder cannot be searched: '
  chmod 700 "$AG282_HOME/src/other/closed"
  rmdir "$AG282_HOME/src/other/closed"
  ag282_tries
  ag282_await test ! -e "$AG282_GUARD/refresh.failed"
  ag282_tries
  ag282_passes 'and once a refresh succeeds it passes again'
fi
: > "$AG282_GUARD/refresh.running"
ag282_tries
ag282_refused 'a refresh that did not finish' 'the last refresh of the stored list did not finish'
ag282_await test ! -e "$AG282_GUARD/refresh.running"
ag282_tries
ag282_passes 'and it is refreshed again behind that refusal'

# An error nobody expected, with a value in its message.
cp "$AG282_GUARD/envcompare.py" "$AG282_HOME/program.kept"
req AG-282.10 AG-282.11
sed -i 's/^def load_values(guard_dir, cwd):$/&\n    raise ValueError("other-made" + "-up-token")/' \
  "$AG282_GUARD/envcompare.py"
ag282_tries
ag282_refused 'an unexpected error, forced inside the program' 'unexpected ValueError' other-made-up-token
req AG-282.10
ag282_scan 'clean'
tok 'and the comparison program says it could not check' 'exit 2' "exit $AG282_ST"
lacks 'without the value' "$AG282_OUT" other-made-up-token
cp "$AG282_HOME/program.kept" "$AG282_GUARD/envcompare.py"
rm -f "$AG282_GUARD/settings.json"
ag282_scan 'clean'
tok 'with no settings the comparison program says it could not check' 'exit 2' "exit $AG282_ST"
cp "$AG282_HOME/settings.kept" "$AG282_GUARD/settings.json"

# --- never shown ----------------------------------------------------------------

requirement AG-282.11 <<'REQ'
- text: Neither a value nor a part of one is printed, written to a file or given
  to a process as an argument: not in a refusal or a notice, not with shell or
  git tracing on, and not by a path or a setting that holds one. The one thing
  kept as it is: the stored list holds the paths of the `.env` files.
  The record of a failed refresh names no path that holds a value.
- from: AG-282
- kind: defect-permitting
- status: active
- direction: refuse-only: the claim is about what a refusal and a check write,
  and every check of it is made on one
REQ
shape_pin 'AG-282.11:refuse-only'
req AG-282.11
ag282_write app a.txt 'other-made-up-token'
ag282_in app env GIT_TRACE=1 GIT_TRACE2=1 GIT_TRACE_SETUP=1 GIT_TRACE_PERFORMANCE=1 \
  SHELLOPTS=xtrace PYTHONVERBOSE=2 git commit -q -m traced
ag282_refused 'with shell and git tracing on' 'a.txt:1: OTHER_TOKEN' other-made-up-token
# The hook run by a tracing shell, on what a push would hand it.
ag282_fresh
ag282_do app branch other-made-up-token
AG282_SHA=$(cd "$AG282_HOME/src/app" && ag282_env git rev-parse HEAD)
AG282_OUT=$(cd "$AG282_HOME/src/app" \
  && printf 'refs/heads/other-made-up-token %s refs/heads/other-made-up-token %040d\n' "$AG282_SHA" 0 \
  | ag282_env bash -x "$AG282_GUARD/hooks/pre-push" origin "$AG282_HOME/unused" 2>&1); AG282_ST=$?
ag282_refused 'the installed hook under bash -x' 'the name of a pushed branch: OTHER_TOKEN' other-made-up-token
ag282_fresh

# Stand-ins for git and for Python that record what they are given.
AG282_ARGS="$AG282_HOME/arguments"
mkdir -p "$AG282_HOME/exec"
ln -s "$(ag282_env git --exec-path)"/* "$AG282_HOME/exec/" 2>/dev/null
rm -f "$AG282_HOME/exec/git"
printf '#!/bin/sh\nprintf "git %%s\\n" "$*" >> "%s"\nexec "%s" "$@"\n' "$AG282_ARGS" "$(command -v git)" \
  > "$AG282_HOME/exec/git"
printf '#!/bin/sh\nprintf "python %%s\\n" "$*" >> "%s"\nexec "%s" "$@"\n' "$AG282_ARGS" \
  "$(cat "$AG282_GUARD/python")" > "$AG282_HOME/exec/python-stand-in"
chmod +x "$AG282_HOME/exec/git" "$AG282_HOME/exec/python-stand-in"
cp "$AG282_GUARD/python" "$AG282_HOME/python.kept"
echo "$AG282_HOME/exec/python-stand-in" > "$AG282_GUARD/python"
ag282_env git init -q --bare "$AG282_HOME/remote.git"
ag282_in app git remote add origin "$AG282_HOME/remote.git"
ag282_write app a.txt 'other-made-up-token'
ag282_in app env GIT_EXEC_PATH="$AG282_HOME/exec" git commit -q -m other-made-up-token
ag282_refused 'a commit under the stand-ins' 'a.txt:1: OTHER_TOKEN' other-made-up-token
ag282_do app commit -q -m leaked
ag282_do app checkout -qb other-made-up-token
ag282_in app env GIT_EXEC_PATH="$AG282_HOME/exec" git push -q origin other-made-up-token
ag282_refused 'a push under the stand-ins' 'a.txt:1: OTHER_TOKEN' other-made-up-token
AG282_GIVEN=$(cat "$AG282_ARGS" 2>/dev/null)
holds 'the stand-in git was the one the hook ran' "$AG282_GIVEN" 'git --no-replace-objects diff-index'
holds 'and the stand-in Python' "$AG282_GIVEN" 'envhook.py pre-push'
# The push the test itself typed is git's own argument, not the guard's.
lacks 'no value in the arguments of a process the guard started' \
  "$(grep -v '^git push ' "$AG282_ARGS")" other-made-up-token
cp "$AG282_HOME/python.kept" "$AG282_GUARD/python"
ag282_do app checkout -q main
ag282_fresh

# A path and a folder name that hold a value are not shown.
mkdir -p "$AG282_HOME/src/other-made-up-token"
printf 'bad line\n' > "$AG282_HOME/src/app/x.env"
printf 'bad line\n' > "$AG282_HOME/src/other-made-up-token/.env"
ag282_env touch -d '2000-01-01' "$AG282_GUARD/files.json"
ag282_tries
ag282_await grep -q other-made-up-token "$AG282_GUARD/files.json"
ag282_tries
holds 'a reason whose path holds a value is named without it' "$AG282_OUT" 'a reason whose path holds a value'
lacks 'and the value is not in it' "$AG282_OUT" other-made-up-token
rm -rf "$AG282_HOME/src/other-made-up-token" "$AG282_HOME/src/app/x.env"

# --- a value that holds several things -------------------------------------------
# Review of PR #285, round 1. Each of these was read as one item, so all but the
# first thing in it passed when written alone.

ag282_machine several
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
TWO_URLS=amqp://u1:first-pw-mu@a-first-mu.corp.invalid,amqp://u2:second-pw-mu@b-second-mu.corp.invalid
SPACED_URLS=https://one-mu7.corp.invalid https://two-mu7.corp.invalid
SEMI_URLS=https://one-mu8.corp.invalid;https://two-mu8.corp.invalid
HOSTS="one-mu9.corp.invalid two-mu9.corp.invalid"
ALLOWED_HOSTS=localhost,127.0.0.1,.allowed-mu.corp.invalid,*
NEUTRAL=localhost spaced-mu4.corp.invalid
MIXED=https://url-mu5.corp.invalid bare-mu5.corp.invalid
SENDER=Acme Support <sender-mu6@mailhost-mu6.corp.invalid>
ARRAY=["https://arr1-mu.corp.invalid","https://arr2-mu.corp.invalid"]
OBJECT={"host":"obj-mu.corp.invalid","password":"obj-pw-made-up","project_id":"proj-mu-4411","methods":["console","export"]}
WRAPPED="{\"db\":{\"secret\":\"wrapped-secret-mu\"}}"
QUERY=postgresql:///x?host=query-host-mu.corp.invalid&sslmode=require
SAS=https://acct-mu.blob.core.windows.net/c?sv=2020&sig=sas-signature-mu
ORIGINS=http://localhost:3000,https://portal-mu.corp.invalid
FLAG=--endpoint=https://flag-user-mu:flag-pw-made-up@flag-mu.corp.invalid
BUS=Endpoint=sb://bus-mu.servicebus.windows.net/;SharedAccessKeyName=RootKey;SharedAccessKey=bus-key-made-up
STORE=DefaultEndpointsProtocol=https;AccountName=storeacct9mu;AccountKey=store-key-made-up
IDS={"client_id":8844221100,"retries":7766554433}
PLAIN_KEYS=["plain-key-one-mu","plain-key-two-mu"]
PINNED=build with leftpad-mu@18.2.0 and ship it
LOGIN_AT=deployer-mu@buildbox-mu
JAAS=org.x.PlainLoginModule required username="jaas-user-mu" password="jaas pw made-up";
API_KEYS=key-one-made-up,key-two-made-up
BASIC_AUTH=basic-user-mu:basic-pw-made-up
GAPPED=https://gap-user-mu:pw with gap@gap-mu.corp.invalid
BY_NUMBER=https://203.0.113.71 the staging box
PIPED=https://203.0.113.72|https://203.0.113.73
TOOL_ARGS=--token=tool-token-made-up
HUB=Endpoint=hub-host-mu.corp.invalid;AccessKey=hub-key-made-up
FEATURES=feature-one-mu,feature-two-mu
NOTICE=see admin-mu.team for help
TEMPLATE={braces-not-json-mu}
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.2
tok 'the installer installs over values that hold several things' 'exit 0' "exit $AG282_ST"
ag282_found 'the second of two addresses: its password' TWO_URLS 'second-pw-mu'
ag282_found 'the second of two addresses: its server' TWO_URLS 'b-second-mu.corp.invalid'
ag282_found 'the second of two addresses with a space between' SPACED_URLS 'two-mu7.corp.invalid'
ag282_found 'the second of two addresses with a semicolon between' SEMI_URLS 'two-mu8.corp.invalid'
ag282_found 'the second of two server names with a space between' HOSTS 'two-mu9.corp.invalid'
ag282_found 'a server in a list beside items that are none' ALLOWED_HOSTS 'allowed-mu.corp.invalid'
ag282_found 'a server name beside localhost' NEUTRAL 'spaced-mu4.corp.invalid'
ag282_found 'a server name after an address' MIXED 'bare-mu5.corp.invalid'
ag282_found 'the server of an address inside a sentence' SENDER 'mailhost-mu6.corp.invalid'
ag282_found 'the second address of a JSON list' ARRAY 'arr2-mu.corp.invalid'
ag282_found 'a server in a JSON object' OBJECT 'obj-mu.corp.invalid'
ag282_found 'a password in a JSON object' OBJECT 'obj-pw-made-up'
ag282_found 'an identifier in a JSON object' OBJECT 'proj-mu-4411'
ag282_found 'a secret in JSON written as an escaped string' WRAPPED 'wrapped-secret-mu'
ag282_clean 'the other words of a JSON object are no values of their own' 'console and export'
ag282_found 'the server of an address query, by its first label' QUERY 'query-host-mu'
ag282_found 'a signature in an address query' SAS 'sas-signature-mu'
ag282_found 'the second of a list of origins' ORIGINS 'portal-mu.corp.invalid'
ag282_clean 'and the scheme of the second is no server name' 'see https://github.example/x for docs'
ag282_found 'the server of an address written after an option' FLAG 'flag-mu.corp.invalid'
ag282_found 'the password of an address written after an option' FLAG 'flag-pw-made-up'
ag282_found 'the server of an address inside a connection string' BUS 'bus-mu.servicebus'
ag282_found 'the access key of a connection string' BUS 'bus-key-made-up'
ag282_found 'the account name of a connection string' STORE 'storeacct9mu'
ag282_found 'an identifier written as a number' IDS '8844221100'
ag282_clean 'another number of the object' '7766554433'
ag282_found 'a key in a list that has no names' PLAIN_KEYS 'plain-key-two-mu'
ag282_clean 'a package and its version in a sentence are no user and server' 'bump leftpad-mu'
ag282_found 'a user at a server of one word, alone' LOGIN_AT 'buildbox-mu'
ag282_found 'a user in pairs mixed with a semicolon' JAAS 'jaas-user-mu'
ag282_found 'a password in quotes among such pairs' JAAS 'jaas pw made-up'
ag282_found 'the second of a list of keys' API_KEYS 'key-two-made-up'
ag282_found 'the password of user:password' BASIC_AUTH 'basic-pw-made-up'
ag282_found 'the user of user:password' BASIC_AUTH 'basic-user-mu'
ag282_found 'a password with a space in an address' GAPPED 'pw with gap'
ag282_found 'the server behind it' GAPPED 'gap-mu.corp.invalid'
ag282_found 'the address of an address with words after it' BY_NUMBER '203.0.113.71'
ag282_found 'the first of two addresses with a bar between' PIPED '203.0.113.72'
ag282_found 'a token written as a pair' TOOL_ARGS 'tool-token-made-up'
ag282_found 'an endpoint that is no address with a scheme' HUB 'hub-host-mu'
ag282_found 'the access key beside it' HUB 'hub-key-made-up'
ag282_clean 'the items of an ordinary list are no values' 'feature-two-mu is on'
ag282_clean 'a dotted word in a sentence is no server name' 'ask admin-mu'
ag282_found 'a value in braces that is not JSON' TEMPLATE '{braces-not-json-mu}'

# --- ordinary words that identify nobody ------------------------------------------

ag282_machine words
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
AZ=vm-mu3.germanywestcentral.cloudapp.provider-mu.invalid
ZONED=redis-mu.xx-north-1.cache-mu.example.invalid
COUNTRY=db-host-mu.example-mu.co.zz
V6=redis://:v6-pw-made-up@[2001:db8::77]:6379
DJANGO_SETTINGS_MODULE=config.settings
WSGI_APPLICATION=config.wsgi.application
DB_IMAGE=postgres:16
APP_IMAGE=registry-mu.corp.invalid/team/img:1
SMTP=smtp://alerts%40post-mu.corp-mu.invalid:pw-mail-made-up@h-mu.example.invalid
KEY_PEM="-----BEGIN PRIVATE KEY-----
MIIEmadeupbodyline9
-----END PRIVATE KEY-----"
BASE=   # optional
HASHED= #s3cret-mu9
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.2
tok 'the installer installs over these words' 'exit 0' "exit $AG282_ST"
ag282_found 'the first label beside an Azure region' AZ 'vm-mu3'
ag282_clean 'an Azure region and service labels' 'germanywestcentral cloudapp'
ag282_clean 'a region as a later label' 'xx-north-1'
ag282_found 'the project id beside it' ZONED 'cache-mu'
ag282_clean 'the domain of a country provider, three labels' 'example-mu'
ag282_found 'an IPv6 address without its brackets' V6 '2001:db8::77'
ag282_clean 'a settings module is no server name' 'read the config'
ag282_clean 'an image name and tag are no server and port' 'start postgres'
ag282_found 'the registry of an image is a server' APP_IMAGE 'registry-mu.corp.invalid'
ag282_found 'the first label of the server a user name ends in' SMTP 'post-mu'
ag282_clean 'the domain of that server' 'corp-mu is invalid'
ag282_clean 'the armour lines of a key' '-----BEGIN PRIVATE KEY----- and -----END PRIVATE KEY-----'
ag282_found 'a line of the key itself' KEY_PEM 'MIIEmadeupbodyline9'
req AG-282.5
ag282_clean 'a comment alone after the = is no value' '# optional'
ag282_found 'a # with no space after it is compared' HASHED '#s3cret-mu9'
req AG-282.4
cat > "$AG282_HOME/.agent-guards/settings.json" <<ENVFILE
{"folders": ["$AG282_HOME/src"],
 "except_values": ["vm-mu3.germanywestcentral.cloudapp.provider-mu.invalid", "VM-MU3.GERMANYWESTCENTRAL.CLOUDAPP.PROVIDER-MU.INVALID", "Vm-Mu3"]}
ENVFILE
ag282_clean 'a server name and its label excepted in another case' 'vm-mu3.germanywestcentral.cloudapp.provider-mu.invalid'

# --- what a name is ----------------------------------------------------------------
# A setting's name is public, is printed and passes. A secret written before an
# `=` is none of those.

ag282_machine names
ag282_repo app
AG282_B64=c2VjcmV0c2VjcmV0c2VjcmV0MTIzNA
AG282_B64_ONE=MIIfakeFAKE9fakeFAKE9fakeFAKE9fakex
cat > "$AG282_HOME/src/app/.env" <<ENVFILE
DB_HOST=db-9.acmecorp.invalid
# db-9.acmecorp.invalid = the production server
U=acmesvc7user
# acmesvc7user = the service user
SVC=svc-acct-mu77
# svc-acct-mu77 = the service user
# $AG282_B64==
# $AG282_B64_ONE=
# sk-live-4eC39HqLyjMADEUP9 = old
# AKIAMADEUP7EXAMPLE9X = old id
KEY_ID=AKIAMADEUP7EXAMPLE9Y
AKIAMADEUP7EXAMPLE9Y=used-before-made-up
# qwertzuiopasdfghjklyxc==
# qazwsxedcrfvtgbyhnujmikolpqazwsxedcrfvt=
# aB3dE6gHj7k = old
my.dotted.key=dotted-value-made-up
my.dotted.empty=
Auth0ClientSecretOfTheApp=
Auth0ClientKeyOfTheApp=auth0-value-made-up
# MULTI="-----BEGIN PRIVATE KEY-----
# QWJjZEVmMTIzNEFiY2RFZjEyMzRBYmNkRWYxMjM0==
# A1B2C=
# -----END PRIVATE KEY-----"
SQ='\$ECRET2024KEY'
BQ=\`\$ECRET2025KEY\`
UQ=\$SOMEREF_NAME
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.4
tok 'the installer installs over these names' 'exit 0' "exit $AG282_ST"
ag282_found 'a value that a comment writes before a = passes no longer: a server' DB_HOST 'db-9.acmecorp.invalid'
ag282_found 'the same: an identifier' U 'acmesvc7user'
ag282_found 'the same: with dashes' SVC 'svc-acct-mu77'
ag282_clean 'a real name with dots passes' 'set my.dotted.key and my.dotted.empty'
ag282_found 'a name whose digits stand together is a name, and is shown' Auth0ClientKeyOfTheApp 'auth0-value-made-up'
# ag282_unnamed <label> <line of the .env> <text> [secret]... -- found, and reported
# by where it stands, not by the text before its `=`
ag282_unnamed() {
  local label=$1 line=$2 text=$3
  shift 3
  [ $# -gt 0 ] || set -- "$text"
  ag282_scan "$text"
  if [ "$AG282_ST" = 10 ] && [[ $AG282_OUT == "line 1: the setting on line $line of $AG282_HOME/src/app/.env" ]]; then
    pass refuse 'found    %s' "$label"
  else
    fail refuse '%s\n         wanted exit 10 and the setting on line %s, got exit=%s\n         it said |%s|' \
      "$label" "$line" "$AG282_ST" "$AG282_OUT"
  fi
  ag282_leak "$label" "$@"
}
req AG-282.5
ag282_unnamed 'a commented-out key on a line of its own, two = after it' 7 "$AG282_B64==" "$AG282_B64"
ag282_unnamed 'the same key without them' 7 "$AG282_B64"
ag282_unnamed 'a commented-out key with one =' 8 "$AG282_B64_ONE"
ag282_unnamed 'a key in a comment that describes it' 9 'sk-live-4eC39HqLyjMADEUP9'
ag282_unnamed 'a key id in such a comment' 10 'AKIAMADEUP7EXAMPLE9X'
req AG-282.4
ag282_found 'a key id that is also written before a =' KEY_ID 'AKIAMADEUP7EXAMPLE9Y'
req AG-282.5
ag282_unnamed 'a long token with padding and no digit' 13 'qwertzuiopasdfghjklyxc=='
ag282_unnamed 'a very long word with one =' 14 'qazwsxedcrfvtgbyhnujmikolpqazwsxedcrfvt='
ag282_unnamed 'a shorter one of both cases, digits in two places, before a description' 15 'aB3dE6gHj7k'
ag282_found 'the last line of a commented-out key block' MULTI \
  'QWJjZEVmMTIzNEFiY2RFZjEyMzRBYmNkRWYxMjM0=='
req AG-282.2
ag282_found 'a $ word in single quotes is literal' SQ '$ECRET2024KEY'
ag282_found 'a $ word in backticks is literal' BQ '$ECRET2025KEY'
ag282_clean 'an unquoted $NAME is a reference' 'run with $SOMEREF_NAME'

req AG-282.13
AG282_OUT=$(ag282_install); AG282_ST=$?
tok 'a trial run over these names succeeds' 'exit 0' "exit $AG282_ST"
lacks 'it prints no text of a commented line that is no name' "$AG282_OUT" "$AG282_B64"
lacks 'nor the second key' "$AG282_OUT" "$AG282_B64_ONE"
lacks 'nor the key in a description' "$AG282_OUT" 'sk-live-4eC39HqLyjMADEUP9'
lacks 'nor a short line of a key block' "$AG282_OUT" 'A1B2C'
lacks 'nor a long one' "$AG282_OUT" 'QWJjZEVm'

mkdir -p "$AG282_HOME/src/held-made-up-dir"
printf 'HELD=held-made-up-dir\n' > "$AG282_HOME/src/app/held.env"
printf '# sk-live-4eC39HqLyjHELD0009 = old\n' > "$AG282_HOME/src/held-made-up-dir/.env"
AG282_OUT=$(ag282_install --apply)
req AG-282.11
ag282_scan 'sk-live-4eC39HqLyjHELD0009'
tok 'a place in a folder whose name is a value is named without the folder' \
  'line 1: a setting on line 1 of a file whose path holds a value' "$AG282_OUT"
# Not the shared leak check: the stored list holds the paths.
lacks 'and nothing of it is printed' "$AG282_OUT" held-made-up-dir

printf '# sk-live-4eC39HqLyjODD00009 = old\n' > "$AG282_HOME/src/app/$(printf 'odd\377').env"
AG282_OUT=$(cd "$AG282_HOME/src/app" && printf 'sk-live-4eC39HqLyjODD00009' \
  | ag282_env PYTHONIOENCODING=utf-8:strict python3 -B "$AG282_HOME/.agent-guards/envcompare.py" scan 2>&1)
AG282_ST=$?
req AG-282.13
tok 'a place whose path is not UTF-8 is still reported' 'exit 10' "exit $AG282_ST"
holds 'with the path escaped' "$AG282_OUT" 'odd\udcff.env'
rm "$AG282_HOME/src/app/$(printf 'odd\377').env"

# --- found nothing is not nothing to check ------------------------------------------

req AG-282.9
ag282_machine nested
ag282_repo lib
ag282_repo app
( cd "$AG282_HOME/src/app" \
    && ag282_env git -c protocol.file.allow=always -c core.hooksPath=/dev/null submodule add -q "$AG282_HOME/src/lib" lib \
    && ag282_env git -c core.hooksPath=/dev/null commit -q -m sub ) >/dev/null 2>&1 \
  || AG282_BROKEN="$AG282_BROKEN|submodule"
mkdir -p "$AG282_HOME/apart"
( cd "$AG282_HOME/src" && ag282_env git init -q --separate-git-dir="$AG282_HOME/apart/sep.git" sep \
    && cd sep && ag282_env git -c core.hooksPath=/dev/null commit -q --allow-empty -m start ) >/dev/null 2>&1 \
  || AG282_BROKEN="$AG282_BROKEN|separate git dir"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
tok 'the installer installs over a submodule' 'exit 0' "exit $AG282_ST"
printf 'SUB_TOKEN=sub-made-up-token\n' > "$AG282_HOME/src/app/lib/fresh.env"
ag282_write app/lib a.txt 'x = sub-made-up-token'
ag282_in app/lib git commit -q -m a
ag282_refused 'a submodule'"'"'s own .env, looked up fresh' 'a.txt:1: SUB_TOKEN' sub-made-up-token
ag282_reset app/lib
ag282_in app/lib git worktree add -q "$AG282_HOME/libtree" -b libtree
( cd "$AG282_HOME/libtree" && echo 'sub-made-up-token' > b.txt && ag282_env git add b.txt )
AG282_OUT=$(cd "$AG282_HOME/libtree" && ag282_env git commit -q -m b 2>&1); AG282_ST=$?
ag282_refused 'the .env of a submodule'"'"'s main work tree, from another of its trees' 'b.txt:1: SUB_TOKEN' \
  sub-made-up-token
rm -f "$AG282_HOME/src/app/lib/fresh.env"
printf 'SEP_TOKEN=sep-made-up-token\n' > "$AG282_HOME/src/sep/fresh.env"
ag282_write sep a.txt 'x = sep-made-up-token'
ag282_in sep git commit -q -m a
ag282_refused 'the .env of a repository whose git folder is elsewhere' 'a.txt:1: SEP_TOKEN' sep-made-up-token
rm -f "$AG282_HOME/src/sep/fresh.env"

# git before 2.36 has no `worktree list -z`.
ag282_repo app2
printf 'OLD_TOKEN=oldgit-made-up-token\n' > "$AG282_HOME/src/app2/.env"
mkdir -p "$AG282_HOME/exec"
ln -s "$(ag282_env git --exec-path)"/* "$AG282_HOME/exec/" 2>/dev/null
rm -f "$AG282_HOME/exec/git"
printf '#!/bin/sh\ncase " $* " in *" worktree list "*" -z "*) exit 129 ;; esac\nexec "%s" "$@"\n' \
  "$(command -v git)" > "$AG282_HOME/exec/git"
chmod +x "$AG282_HOME/exec/git"
ag282_write app2 a.txt clean
ag282_in app2 env GIT_EXEC_PATH="$AG282_HOME/exec" git commit -q -m old
ag282_passes 'a commit under a git that has no worktree list -z'
ag282_write app2 b.txt 'oldgit-made-up-token'
ag282_in app2 env GIT_EXEC_PATH="$AG282_HOME/exec" git commit -q -m old
ag282_refused 'and it still finds this repository'"'"'s values' 'b.txt:1: OLD_TOKEN' oldgit-made-up-token

# --- one entry does not stop everything -------------------------------------------

ag282_machine stops
ag282_repo app
ag282_repo old/inner
printf 'INNER_TOKEN=inner-made-up-token\n' > "$AG282_HOME/src/old/inner/.env"
ln -s "$AG282_HOME/src/loop" "$AG282_HOME/src/loop"
ag282_env git init -q --bare "$AG282_HOME/src/mirror.git"
ag282_env git -C "$AG282_HOME/src/app" push -q "$AG282_HOME/src/mirror.git" main:refs/heads/fix.env \
  >/dev/null 2>&1 || AG282_BROKEN="$AG282_BROKEN|push to the bare repository"
ag282_do app checkout -qb fix.env
ag282_do app commit -q --allow-empty -m on-it
mkdir -p "$AG282_HOME/old/kept"
printf 'KEPT_TOKEN=kept-made-up-token\n' > "$AG282_HOME/old/kept/.env"
ag282_env git init -q "$AG282_HOME/outside-repo"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --folder "$AG282_HOME/old/kept" \
  --exclude '*/old' --exclude '*/home' --apply); AG282_ST=$?
req AG-282.9
tok 'a link to itself and branches named like .env files stop nothing' 'exit 0' "exit $AG282_ST"
ag282_found 'a configured folder is not excluded by what is above it' KEPT_TOKEN 'kept-made-up-token'
printf 'OUT_TOKEN=outside-made-up-token\n' > "$AG282_HOME/outside-repo/.env"
( cd "$AG282_HOME/outside-repo" && echo outside-made-up-token > a.txt && ag282_env git add a.txt )
AG282_OUT=$(cd "$AG282_HOME/outside-repo" && ag282_env git commit -q -m a 2>&1); AG282_ST=$?
ag282_refused 'nor is a repository by the home folder it is in' 'a.txt:1: OUT_TOKEN' outside-made-up-token
ag282_write app a.txt clean
ag282_in app git commit -q -m clean
ag282_passes 'a commit on a branch named fix.env'
ag282_write old/inner a.txt 'inner-made-up-token'
ag282_in old/inner git commit -q -m a
ag282_passes 'an excluded folder above the repository excludes its files there too'
ag282_clean 'and they are excluded elsewhere' 'inner-made-up-token'
ln -s "$AG282_HOME/src/app/self.env" "$AG282_HOME/src/app/self.env"
ag282_write app b.txt clean
req AG-282.10
ag282_in app git commit -q -m clean
ag282_refused 'a link to itself with the name of an .env file' "cannot be read: $AG282_HOME/src/app/self.env"
rm -f "$AG282_HOME/src/app/self.env"
ag282_env git init -q "$AG282_HOME/src/gone"
printf 'GONE=1\n' > "$AG282_HOME/src/gone/x.env"
req AG-282.9
ag282_env git init -q --bare "$AG282_HOME/onward.git"
AG282_OUT=$(cd "$AG282_HOME/src/mirror.git" && ag282_env git push -q "$AG282_HOME/onward.git" fix.env 2>&1)
AG282_ST=$?
ag282_passes 'a push from a repository that has no work tree'
ag282_env touch -d '2000-01-01' "$AG282_HOME/.agent-guards/files.json"
ag282_scan 'clean'
ag282_await grep -q 'gone/x.env' "$AG282_HOME/.agent-guards/files.json"
rm "$AG282_HOME/src/gone/x.env"
mkdir "$AG282_HOME/src/gone/x.env"
ag282_in app git commit -q -m clean
ag282_passes 'a listed file that became a folder'

# --- a refresh that did not happen ----------------------------------------------------

ag282_machine stale
ag282_repo app
printf 'API_TOKEN=%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.10
tok 'the installer installs for the refreshes' 'exit 0' "exit $AG282_ST"
AG282_GUARD="$AG282_HOME/.agent-guards"
ag282_write app a.txt clean
# A refresh that dies without a word: the check has left its request behind.
cp "$AG282_GUARD/envcompare.py" "$AG282_HOME/program.kept"
sed -i 's/^def refresh(guard_dir):$/&\n    return/' "$AG282_GUARD/envcompare.py"
touch -d '2000-01-01' "$AG282_GUARD/files.json"
ag282_scan 'clean'
tok 'a check that asks for a refresh says so where it will be seen' 'asked' \
  "$([ -e "$AG282_GUARD/refresh.due" ] && echo asked || echo 'not asked')"
cp "$AG282_HOME/program.kept" "$AG282_GUARD/envcompare.py"
if [ "$(id -u)" != 0 ]; then
  touch -d '2000-01-01' "$AG282_GUARD/files.json"
  : > "$AG282_GUARD/refresh.due"
  chmod 500 "$AG282_GUARD"
  ag282_tries
  ag282_refused 'a list that cannot be refreshed' 'the stored list cannot be refreshed'
  chmod 700 "$AG282_GUARD"
fi
ag282_await test ! -e "$AG282_GUARD/refresh.running"
touch "$AG282_GUARD/files.json"
touch -d '2000-01-01' "$AG282_GUARD/refresh.due"
ag282_tries
ag282_refused 'a refresh that was asked for and never came' 'the stored list was not refreshed'
ag282_await test ! -e "$AG282_GUARD/refresh.due"
ag282_tries
ag282_passes 'and it passes once a refresh has come'
req AG-282.9
ag282_settled
printf 'LATE=late-made-up-token\n' > "$AG282_HOME/src/late.env"
touch -d '10 minutes ago' "$AG282_GUARD/files.json"
ag282_tries
ag282_await grep -q 'late.env' "$AG282_GUARD/files.json"
tok 'a list some minutes old is refreshed' 'listed' \
  "$(grep -q 'late.env' "$AG282_GUARD/files.json" && echo listed || echo 'not listed')"
req AG-282.10
if [ "$(id -u)" != 0 ]; then
  mkdir -p "$AG282_HOME/src/closed"
  chmod 000 "$AG282_HOME/src/closed"
  rm "$AG282_HOME/src/late.env"
  ag282_await test ! -e "$AG282_GUARD/refresh.running"
  AG282_LIST=$(cat "$AG282_GUARD/files.json")
  touch -d '2000-01-01' "$AG282_GUARD/files.json"
  ag282_scan 'clean'
  ag282_await test -e "$AG282_GUARD/refresh.failed"
  tok 'a refresh that could not search everything keeps the list it had' "$AG282_LIST" \
    "$(cat "$AG282_GUARD/files.json")"
  chmod 700 "$AG282_HOME/src/closed"
  rmdir "$AG282_HOME/src/closed"
fi

# --- the pushes the first fixtures missed ---------------------------------------------

req AG-282.8
ag282_machine sent
ag282_repo app
printf 'API_TOKEN=%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
tok 'the installer installs for these pushes' 'exit 0' "exit $AG282_ST"
ag282_env git init -q --bare "$AG282_HOME/remote.git"
ag282_in app git remote add origin "$AG282_HOME/remote.git"
ag282_in app git push -q origin main
ag282_passes 'a clean first push of this repository'
ag282_env git init -q "$AG282_HOME/src/rooted"
ag282_write rooted r.txt "$AG282_TOKEN"
ag282_do rooted commit -q -m root
ag282_env git init -q --bare "$AG282_HOME/rooted.git"
ag282_in rooted git push -q "$AG282_HOME/rooted.git" HEAD:refs/heads/main
ag282_refused 'a value in a root commit' 'r.txt:1: API_TOKEN' "$AG282_TOKEN"
ag282_in app git push -q origin "main:refs/notes/$AG282_TOKEN"
ag282_refused 'the name of a ref that is no branch or tag' 'the name of a pushed ref: API_TOKEN' "$AG282_TOKEN"
AG282_SHA=$(cd "$AG282_HOME/src/app" \
  && printf 'tree %s\nparent %s\nauthor f <f@example.invalid> 0 +0000\ncommitter f <f@example.invalid> 0 +0000\nx-note %s\n\nwork\n' \
     "$(ag282_env git rev-parse 'HEAD^{tree}')" "$(ag282_env git rev-parse HEAD)" "$AG282_TOKEN" \
  | ag282_env git hash-object -t commit -w --stdin) || AG282_BROKEN="$AG282_BROKEN|commit with a header"
ag282_in app git push -q origin "$AG282_SHA:refs/heads/header"
ag282_refused 'a value in a header of a commit' 'header: API_TOKEN' "$AG282_TOKEN"
ag282_from_start byold
ag282_commit o.txt "$AG282_TOKEN"
ag282_around "$AG282_HOME/remote.git" byold
ag282_commit p.txt clean
ag282_in app git push -q "$AG282_HOME/remote.git" byold
ag282_passes 'what the ref pushed to already holds is not checked again'
ag282_branch shallow-merge
ag282_commit s.txt side
ag282_from_start shallow-other
ag282_commit t.txt side
ag282_do app checkout -q shallow-merge
ag282_do app merge -q --no-ff --no-commit shallow-other
ag282_write app sneaked.txt "$AG282_TOKEN"
ag282_do app commit -q --no-verify -m merged
ag282_env git clone -q --depth 1 --branch shallow-merge "file://$AG282_HOME/src/app" "$AG282_HOME/src/shallow" \
  >/dev/null 2>&1 || AG282_BROKEN="$AG282_BROKEN|shallow clone"
ag282_env git init -q --bare "$AG282_HOME/far.git"
ag282_env git -C "$AG282_HOME/far.git" config receive.shallowUpdate true
ag282_in shallow git push -q "file://$AG282_HOME/far.git" shallow-merge
ag282_refused 'a merge at the edge of a shallow clone' 'sneaked.txt:1: API_TOKEN' "$AG282_TOKEN"
ag282_do app checkout -q main
ag282_write app kind.txt plain
ag282_do app commit -q -m plain
( cd "$AG282_HOME/src/app" && rm kind.txt && ln -s "$AG282_TOKEN" kind.txt && ag282_env git add kind.txt )
req AG-282.1
ag282_in app git commit -q -m link
ag282_refused 'a file that became a link' 'kind.txt:1: API_TOKEN' "$AG282_TOKEN"
ag282_do app reset -q --hard
req AG-282.7
ag282_write app n.txt abbreviated
ag282_in app env "GIT_EDITOR=sed -i '1a # $AG282_TOKEN'" git commit -q --clea=whitespace -e -m clean
ag282_refused 'a comment line kept by --cleanup shortened' 'commit message, line 2: API_TOKEN' "$AG282_TOKEN"

# The pre-push hook whose standard input could not be read has checked nothing.
req AG-282.10
mkdir -p "$AG282_HOME/nocat"
printf '#!/bin/sh\nexit 1\n' > "$AG282_HOME/nocat/cat"
chmod +x "$AG282_HOME/nocat/cat"
ag282_do app reset -q --hard
ag282_from_start unread
ag282_commit q.txt "$AG282_TOKEN"
ag282_in app env PATH="$AG282_HOME/nocat:$AG282_PATH" git push -q origin unread
ag282_refused 'what git sends the push hook cannot be read' 'could not be read' "$AG282_TOKEN"

# --- review of PR #285, round 2 ----------------------------------------------------
# A value under a key nobody recognised is compared. What is left out is a
# harmless key, or plain words, and the trial run names it.

ag282_machine keys
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
TURSO=libsql://mydb-mu7.example.invalid?authToken=eyJhbGciOi.mu.def
QUERY=https://h-qs.corp.invalid/x?auth_token=authtok-made-up-1&passwd=hunter2hunter&api-key=k12345678&deploy_ref=dpl-7Hq2x9&sslmode=verify-full
AI=InstrumentationKey=1111aaaa-22bb-33cc;IngestionEndpoint=https://eu-mu9.in.monitor.invalid/
API_KEYS={"openai":"sk-abcdef-123456789"}
CONFIG={"apiKeys":["sk-conf-987654321"]}
PAIRS=primary=db-one-mu.corp.invalid,replica=db-two-mu.corp.invalid
NOVEL=Endpoint=h-np.corp.invalid;Warehouse=wh9x7-made-up;Mode=ReadOnly;Application Name=Reporting9Svc77
NOVEL_JSON={"tenant_ref":"tnt-4411-made-up","level":"warning","pairing":"correct-horse","unit":"image/png","schema":"Sch3ma77x"}
UNDER_SECRET={"password":"sunflower"}
SEVERAL_TOKENS={"first":"plainsecretword"}
KEYED={"sk-4eC39HqLyjMADEUP9zz":"team"}
MIXED_LIST=item-9x7q2-mu,second,third
PASSED={"db_pass":"moonbeam","ids":"starlight","clientId":"sunshine"}
TOOL={"authtoken":"sunbeam"}
NESTED={"api_keys":{"openai":"plainwordx"}}
PROSE=correcthorse batterystaple purple
LONG_PAIRS=a=four-plain-words-here;b=qwertyuiopasdfgh;c=AbCdEfGh;d=123456789
USERED=Server=s2-mu.corp.invalid;User Id=role.projref9mu;x=1
JSON_USER={"user":"role.projref8mu"}
SPACED_KEYS=spaced-key-one-mu9 spaced-key-two-mu9
LONG_MEMBER={"note":"correcthorse batterystaple purple"}
CAMEL_USER={"userId":"role.projref7mu"}
BANNER=welcome to zq7-mu9x today
GREETING=Hello, welcome to the app, world!
LOOSE_KEY={'sk-4eC39HqLyjMADEUP9yy':'team',}
TENANT=tenant-name-made-up
BY_TENANT={"tenant-name-made-up":"team"}
TAILED=Password=pw-cut-mu-9;junk
DOUBT=Password=ab;Hunterword=sunshine;x=1
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.2
tok 'the installer installs over keys nobody listed' 'exit 0' "exit $AG282_ST"
ag282_found 'a token in a query' TURSO 'eyJhbGciOi.mu.def'
ag282_found 'another spelling of a token key' QUERY 'authtok-made-up-1'
ag282_found 'a password under an unlisted spelling' QUERY 'hunter2hunter'
ag282_found 'a key with a dash' QUERY 'k12345678'
ag282_found 'a value under a query key nobody knows' QUERY 'dpl-7Hq2x9'
ag282_found 'an instrumentation key' AI '1111aaaa-22bb-33cc'
ag282_found 'a key in an object, under any name' API_KEYS 'sk-abcdef-123456789'
ag282_found 'a key in a list inside an object' CONFIG 'sk-conf-987654321'
ag282_found 'the first of two servers in pairs with commas' PAIRS 'db-one-mu'
ag282_found 'the second' PAIRS 'db-two-mu'
ag282_found 'a value under a pair key nobody knows' NOVEL 'wh9x7-made-up'
ag282_found 'a value under a JSON key nobody knows' NOVEL_JSON 'tnt-4411-made-up'
ag282_clean 'plain words under such keys are no values' 'ReadOnly, warning, correct-horse, image/png, verify-full'
ag282_clean 'a harmless key holds no value, whatever stands under it' 'Reporting9Svc77 Sch3ma77x'
ag282_found 'a plain word under a key that names a secret' UNDER_SECRET 'sunflower'
ag282_found 'a plain word in an object whose setting names secrets' SEVERAL_TOKENS 'plainsecretword'
ag282_found 'a key of an object that is itself a token' KEYED 'sk-4eC39HqLyjMADEUP9zz'
ag282_found 'an item of a list that is not a plain word' MIXED_LIST 'item-9x7q2-mu'
ag282_found 'a plain word under a key whose last word names a password' PASSED 'moonbeam'
ag282_found 'under a plural of such a word' PASSED 'starlight'
ag282_found 'under a key written in camel case' PASSED 'sunshine'
ag282_found 'under a key that ends in such a word' TOOL 'sunbeam'
ag282_found 'under an object whose own key names secrets' NESTED 'plainwordx'
ag282_found 'a text too long to be plain words' PROSE 'correcthorse batterystaple purple'
ag282_found 'more than three words' LONG_PAIRS 'four-plain-words-here'
ag282_found 'a word too long to be plain' LONG_PAIRS 'qwertyuiopasdfgh'
ag282_found 'letters of both cases that are no words' LONG_PAIRS 'AbCdEfGh'
ag282_found 'a number too long to be a setting' LONG_PAIRS '123456789'
ag282_found 'the project id in a user of a pair' USERED 'projref9mu'
ag282_found 'the project id in a user of an object' JSON_USER 'projref8mu'
ag282_found 'a member too long to be plain words' LONG_MEMBER 'correcthorse batterystaple purple'
ag282_found 'the project id in a user under a longer key' CAMEL_USER 'projref7mu'
ag282_found 'the second of keys with a space between' SPACED_KEYS 'spaced-key-two-mu9'
ag282_found 'a password before a semicolon that no pair follows' TAILED 'pw-cut-mu-9'
ag282_clean 'the words of a greeting are no values' 'say Hello to the world!'
ag282_clean 'nor its phrase' 'welcome to the app'
ag282_clean 'the words of a value are no items of a list' 'see zq7-mu9x'
ag282_clean 'a pair of a connection string is no item of a list' 'Mode=ReadOnly'
req AG-282.13
AG282_OUT=$(ag282_install); AG282_ST=$?
tok 'a trial run over them succeeds' 'exit 0' "exit $AG282_ST"
# ag282_section is defined with the installer's checks, further down.
AG282_SAID=$(printf '%s\n' "$AG282_OUT" | awk 'index($0, "Not compared") == 1 { f = 1; next } /^[^ ]/ { f = 0 } f')
holds 'it names a plain word it left out, by its key' "$AG282_SAID" '  NOVEL: Mode (plain words)'
holds 'and a harmless key' "$AG282_SAID" '  NOVEL: Application Name (a harmless key)'
holds 'and a member of an object' "$AG282_SAID" '  NOVEL_JSON: level (plain words)'
lacks 'a key that looks generated is not named' "$AG282_OUT" 'sk-4eC39HqLyjMADEUP9yy'
lacks 'nor a key that is a value' "$AG282_OUT" 'tenant-name-made-up'
lacks 'nor what may be part of a password before it' "$AG282_OUT" 'Hunterword'
holds 'which is named as a key' "$AG282_SAID" '  DOUBT: a key (plain words)'
holds 'and a plain item of a list' "$AG282_SAID" '  MIXED_LIST: an item of a list (plain words)'
lacks 'and no value of them' "$AG282_OUT" 'Reporting9Svc77'

# --- the pieces of a value are cut where any tool would cut them --------------------

ag282_machine cuts
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
REDIS=myredis77-mu.example.invalid:6380,password=Zk3abcdefGhijkl9=,ssl=True
SQL=Server=s-mu.corp.invalid;Password="p;wsecret99";Database=x
ODBC=Driver={ODBC Driver 18};Pwd={br;ace-made-up};
HOST6=[2001:db8::77aa]:5432
BARE6=2001:db8::88bb
SPACED6=2001:db8::99aa 2001:db8::99bb
SHELL_PW=abcd1234xy; export SHELL_PW
export FOO=barbarbar1 BAZ=quxquxqux2
export QFOO="quoted first mu" QBAZ="quoted second mu"
QSH="semi-quoted-mu"; export QSH
LOOSE={"password":"pw-mu-5555",}
SINGLE_JS={'password':'pw-mu-6666'}
LIBPQ=host=h-lq.corp.invalid password=lqpw-made-up user=lq-user-mu
COMMA_PW=password=ab,cdefgh99-mu
HEAD=head-made-up-part;retries=3
export FIRST_ONE=first-made-up-1 SECOND_ONE=sunflowers
export THIRD_ONE=third-made-up-1 lowerpart=lower-made-up-9
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.5
tok 'the installer reads every one of these cuts' 'exit 0' "exit $AG282_ST"
ag282_found 'a password before a comma and the next pair' REDIS 'Zk3abcdefGhijkl9='
ag282_found 'a quoted password that holds a semicolon' SQL 'p;wsecret99'
ag282_found 'a braced one' ODBC 'br;ace-made-up'
ag282_found 'an IPv6 address in brackets with a port' HOST6 '2001:db8::77aa'
ag282_found 'a bare IPv6 address' BARE6 '2001:db8::88bb'
ag282_found 'the second of two bare IPv6 addresses' SPACED6 '2001:db8::99bb'
ag282_found 'a value before ; export' SHELL_PW 'abcd1234xy'
ag282_found 'the first of two assignments after export' FOO 'barbarbar1'
ag282_found 'the second' BAZ 'quxquxqux2'
ag282_found 'the first of two quoted ones' QFOO 'quoted first mu'
ag282_found 'the second quoted one' QBAZ 'quoted second mu'
ag282_found 'a quoted value before ; export' QSH 'semi-quoted-mu'
ag282_clean 'the shell words after it are no values' 'export SHELL_PW and export QSH'
ag282_found 'a password in JSON with a trailing comma' LOOSE 'pw-mu-5555'
ag282_found 'a password in single-quoted braces' SINGLE_JS 'pw-mu-6666'
ag282_found 'a password between spaced pairs' LIBPQ 'lqpw-made-up'
ag282_found 'the user after it' LIBPQ 'lq-user-mu'
ag282_found 'a password that holds a comma, whole' COMMA_PW 'ab,cdefgh99-mu'
ag282_found 'what stands before the first pair' HEAD 'head-made-up-part'
ag282_found 'a plain word an export line assigns second' SECOND_ONE 'sunflowers'
req AG-282.4
ag282_scan 'lower-made-up-9'
holds 'what stands before a later = in lower case is no name that is shown' "$AG282_OUT" \
  'the setting on line'
lacks 'and it is not in the output' "$AG282_OUT" 'lowerpart'
req AG-282.5

# --- one value, spelled otherwise ----------------------------------------------------

requirement AG-282.14 <<'REQ'
- text: A value is found also where the text spells it otherwise:
  percent-encoded, with backslash escapes, as HTML entities, with `$$` for `$`,
  or in base64; and a value an `.env` file holds in base64 is found written
  plainly.
- from: AG-282
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-282.14'

ag282_machine spelled
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
DB_PASSWORD=Pw@rd/Zq81xx
AMP_PASSWORD=a&b<c-made-up
DOLLAR_PASSWORD='pa$word-made-up'
PLAIN_TOKEN=plain-token-made-up
UNI_PASSWORD=Ünï-made-up-pw
ENCODED_PASSWORD=ZG9ja2VyLW1hZGUtdXAtcGFzcw==
SPACED_PASSWORD=spaced made up pw
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.14
tok 'the installer installs over the values spelled otherwise' 'exit 0' "exit $AG282_ST"
ag282_b64() { printf '%s' "$1" | base64 -w0; }
ag282_found 'percent-encoded in an address' DB_PASSWORD 'postgres://u:Pw%40rd%2FZq81xx@h/db' 'Pw@rd/Zq81xx'
ag282_found 'percent-encoded in lower case' DB_PASSWORD 'Pw%40rd%2fZq81xx' 'Pw@rd/Zq81xx'
ag282_found 'a space written as + in a query' SPACED_PASSWORD 'q=spaced+made+up+pw&x=%31' 'spaced made up pw'
ag282_found 'with an escaped slash, as JSON may' DB_PASSWORD '"Pw@rd\/Zq81xx"' 'Pw@rd/Zq81xx'
ag282_found 'as a unicode escape' UNI_PASSWORD '"\u00dcn\u00ef-made-up-pw"' 'Ünï-made-up-pw'
ag282_found 'as HTML entities' AMP_PASSWORD 'a&amp;b&lt;c-made-up' 'a&b<c-made-up'
ag282_found 'with $$ for $, as a compose file writes it' DOLLAR_PASSWORD 'pa$$word-made-up' 'pa$word-made-up'
ag282_found 'in base64, as a Kubernetes secret holds it' PLAIN_TOKEN \
  "  token: $(ag282_b64 plain-token-made-up)" plain-token-made-up
ag282_found 'in base64 of the URL alphabet, unpadded' DB_PASSWORD \
  "$(ag282_b64 'Pw@rd/Zq81xx??>>' | tr '+/' '-_' | tr -d '=')" 'Pw@rd/Zq81xx'
ag282_found 'in base64 of a whole file' PLAIN_TOKEN \
  "$(ag282_b64 "$(printf 'A=1\nTOKEN=plain-token-made-up\n')")" plain-token-made-up
ag282_found 'percent-encoded inside base64' DB_PASSWORD \
  "$(ag282_b64 'postgres://u:Pw%40rd%2FZq81xx@h/db')" 'Pw@rd/Zq81xx'
ag282_found 'a value the .env holds in base64, written plainly' ENCODED_PASSWORD 'docker-made-up-pass'
printf 'x = Pw%%40rd%%2FZq81xx\n' | iconv -f UTF-8 -t UTF-16 > "$AG282_HOME/src/app/wide.txt"
ag282_in app git add wide.txt
ag282_in app git commit -q -m wide
ag282_refused 'percent-encoded in a UTF-16 file' 'wide.txt:' 'Pw@rd/Zq81xx' 'Pw%40rd%2FZq81xx'
ag282_reset app
ag282_clean 'base64 of something else' "$(ag282_b64 'nothing of anyone at all')"
printf 'data:\n  token: %s\n' "$(ag282_b64 plain-token-made-up)" > "$AG282_HOME/src/app/secret.yaml"
ag282_in app git add secret.yaml
ag282_in app git commit -q -m secret
ag282_refused 'a commit of such a manifest' 'secret.yaml:2: PLAIN_TOKEN' plain-token-made-up \
  "$(ag282_b64 plain-token-made-up)"
ag282_reset app

# --- what an editor leaves, and what is encrypted ------------------------------------

ag282_machine editors
ag282_repo app
printf 'API_TOKEN=%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
printf 'b0VIM\0\0binary' > "$AG282_HOME/src/app/.env.swp"
printf 'b0VIM\0\0binary' > "$AG282_HOME/src/app/.env.local.swo"
printf 'Vim\x9fUnDo\0\0' > "$AG282_HOME/src/app/.env.un~"
printf '\0kate' > "$AG282_HOME/src/app/.env.kate-swp"
printf '\x85\x02\0\x0e' > "$AG282_HOME/src/app/.env.gpg"
printf 'Salted__\0\0\0' > "$AG282_HOME/src/app/.env.enc"
printf -- '-----BEGIN AGE ENCRYPTED FILE-----\nabc\n' > "$AG282_HOME/src/app/.env.age"
printf -- '-----BEGIN PGP MESSAGE-----\n\nabc\n' > "$AG282_HOME/src/app/prod.env.asc"
ln -s 'someone@host.invalid.4242:1' "$AG282_HOME/src/app/.#.env"
printf 'OLD_TOKEN=backup-made-up-token\n' > "$AG282_HOME/src/app/.env.local~"
printf 'Auth0M2MClientId=\nS3V4Signature=\nOAuth2ClientV2Id=\nSOME_SEPARATOR==\n' \
  > "$AG282_HOME/src/app/blank.env"
printf 'OAuth2ClientV2Ids12=\nAuth0M2MClientIdForTheApp2=\n' >> "$AG282_HOME/src/app/blank.env"
printf 'c2VjcmV0c2VjcmV0c2VjcmV0MTIzNA==\n' > "$AG282_HOME/src/app/bare.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.9
tok 'swap, undo, lock and encrypted files stop nothing' 'exit 0' "exit $AG282_ST"
ag282_write app a.txt 'Auth0M2MClientId S3V4Signature OAuth2ClientV2Id SOME_SEPARATOR' \
  'OAuth2ClientV2Ids12 Auth0M2MClientIdForTheApp2'
ag282_in app git commit -q -m clean
ag282_passes 'a commit beside them, with blank settings whose names look generated'
ag282_found 'an editor'"'"'s backup is read' OLD_TOKEN 'backup-made-up-token'
req AG-282.5
ag282_scan 'c2VjcmV0c2VjcmV0c2VjcmV0MTIzNA=='
holds 'a key on a line of its own is compared' "$AG282_OUT" 'line 1: the setting on line 1 of '
ag282_leak 'and not shown' c2VjcmV0c2VjcmV0c2VjcmV0MTIzNA
req AG-282.13
AG282_OUT=$(ag282_install); AG282_ST=$?
AG282_SAID=$(printf '%s\n' "$AG282_OUT" | awk 'index($0, "Left out") == 1 { f = 1; next } /^[^ ]/ { f = 0 } f')
holds 'the trial run says why an editor'"'"'s file is left out' "$AG282_SAID" \
  "$AG282_HOME/src/app/.env.swp (an editor's file)"
holds 'and an encrypted one' "$AG282_SAID" "$AG282_HOME/src/app/.env.gpg (an encrypted file)"

# --- review of PR #285, round 3 ----------------------------------------------------
# A key can be a server name or an address: it is read as a value is, and only
# one written as an identifier is printed.

ag282_machine rolekeys
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
ROLES={"db-7-mu.acmecorp.invalid":"primary","jane.roe@acmecorp.invalid":"admin"}
NESTED_KEY={"db-8-mu.acmecorp.invalid":{"role":"primary"}}
PAIR_KEYS=db-9-mu.acmecorp.invalid=primary;bob.roe@pairmail.invalid=admin
ONE_PAIR=carl.roe@onemail.invalid=standby
LOOSE_KEYS={'db-10-mu.acmecorp.invalid':'primary',}
WORD_KEYS={"api.keyhost.invalid":"primary"}
PROPS={"spring.datasource.url":"primary","Dfile.encoding":"replica"}
QUERY_KEY=https://h.example.invalid/?db-11-mu.acmecorp.invalid=primary
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.2
tok 'the installer installs over keys that are addresses' 'exit 0' "exit $AG282_ST"
ag282_found 'a server name that is a key: its first label' ROLES 'db-7-mu'
ag282_found 'an e-mail address that is a key' ROLES 'jane.roe@acmecorp.invalid'
ag282_found 'the key of an object inside an object' NESTED_KEY 'db-8-mu'
ag282_found 'a server name that is the key of a pair' PAIR_KEYS 'db-9-mu'
ag282_found 'an address left of the = of a single pair' ONE_PAIR 'carl.roe@onemail.invalid'
ag282_found 'the key of a loose brace' LOOSE_KEYS 'db-10-mu'
ag282_found 'a server name that is the key of a query' QUERY_KEY 'db-11-mu'
ag282_found 'a server name of plain words that is a key, ending as a domain does' WORD_KEYS 'api.keyhost.invalid'
ag282_clean 'a property name is no server name' 'spring into the datasource; Dfile'
req AG-282.13
AG282_OUT=$(ag282_install); AG282_ST=$?
tok 'a trial run over them succeeds' 'exit 0' "exit $AG282_ST"
AG282_SAID=$(printf '%s\n' "$AG282_OUT" | awk 'index($0, "Not compared") == 1 { f = 1; next } /^[^ ]/ { f = 0 } f')
lacks 'it prints no server name that was a key' "$AG282_OUT" 'acmecorp'
lacks 'nor an e-mail address' "$AG282_OUT" 'roe@'
lacks 'nor a key that is no identifier, compared or not' "$AG282_OUT" 'spring.datasource.url'
holds 'what stood under one is named as under a key' "$AG282_SAID" '  ROLES: a key (plain words)'

# --- identities, and JSON however deep -----------------------------------------------

ag282_machine identities
ag282_repo app
AG282_J8=$(printf '{"password":"yy-made-up-8"}' | base64 -w0)
AG282_J9=$(printf '{"password":"xx-made-up-9"}' | base64 -w0)
AG282_J3=$(printf '%%7B%%22password%%22%%3A%%22pq-made-up-3%%22%%7D' | base64 -w0)
AG282_U3=$(printf 'postgres://u:pct%%40held-made-up@h-p.example.invalid/x' | base64 -w0)
cat > "$AG282_HOME/src/app/.env" <<ENVFILE
DSN=postgres://h-mu.example.invalid/x?project=acmecorpmu&Tenant=bigtenantmu
IDS_JSON={"passphrase":"sunshine","projectRef":"rainfall","login":"janedoe","organization":"oaktree"}
ALLOWED_USERS=alicemu,bobbymu
TENANT=firstten,secondten
NESTED={"cfg":"{\\"password\\":\\"zz-made-up-7\\"}"}
BLOB={"blob":"$AG282_J8"}
HELD=$AG282_J9
HELD_ENCODED=$AG282_J3
HELD_URL=$AG282_U3
PIN_HELD=bTRrdjk=
PAIR_JSON=opts={"password":"ww-made-up-1"};x=1
QUERY_JSON=https://h.example.invalid/?cfg=%7B%22password%22%3A%22vv-made-up-2%22%7D
PIN=k7wq9
PIN4=q8zj
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.2
tok 'the installer installs over identities and nested values' 'exit 0' "exit $AG282_ST"
ag282_found 'a project under a query key' DSN 'acmecorpmu'
ag282_found 'a tenant' DSN 'bigtenantmu'
ag282_found 'a passphrase of one plain word' IDS_JSON 'sunshine'
ag282_found 'a project reference written in camel case' IDS_JSON 'rainfall'
ag282_found 'a login' IDS_JSON 'janedoe'
ag282_found 'an organization' IDS_JSON 'oaktree'
ag282_found 'an item of a list of users' ALLOWED_USERS 'bobbymu'
ag282_found 'an item of a list under a singular identity name' TENANT 'secondten'
ag282_found 'JSON inside JSON' NESTED 'zz-made-up-7'
ag282_found 'JSON held in base64 inside JSON' BLOB 'yy-made-up-8'
ag282_found 'JSON a value holds in base64' HELD 'xx-made-up-9'
ag282_found 'percent-encoded JSON a value holds in base64' HELD_ENCODED 'pq-made-up-3'
ag282_found 'the decoded password of an address a value holds in base64' HELD_URL 'pct@held-made-up'
ag282_found 'five characters a value holds in eight of base64' PIN_HELD 'm4kv9'
ag282_found 'JSON as the value of a pair' PAIR_JSON 'ww-made-up-1'
ag282_found 'JSON percent-encoded in a query' QUERY_JSON 'vv-made-up-2'
req AG-282.14
ag282_found 'five characters in base64 with its padding' PIN 'pin: azd3cTk=' k7wq9
ag282_found 'four characters in base64' PIN4 "pin: $(printf q8zj | base64)" q8zj

# --- shapes that are common in .env files (AG-288) ----------------------------------------

ag282_machine shapes
ag282_repo app
AG282_BASIC=$(printf 'basicuser-mu:pw-basic-made-up' | base64 -w0)
cat > "$AG282_HOME/src/app/.env" <<ENVFILE
AUTH_HEADER=Bearer tok-made-up-mu-1
OTEL_HEADERS=Authorization=Bearer otl-made-up-5566
BASIC_HEADER=Basic $AG282_BASIC
NOTE=Basic setup
API_KEYS=svc1:tok-made-up-11,svc2:tok-made-up-22
BASIC_AUTH_USERS=annmu:pw-made-up-1x,bobmu:pw-made-up-2x
NEO4J_AUTH=neo4j/neopw-made-up7
API_KEY=svc9:tok-made-up-99
DB=\${DB_PASSWORD:-fallback-made-up9}
URL_DEF=postgres://u:\${PW:-urldefault-made-up}@h-d.example.invalid/x
EMOJI=pw😀-made-up-x
HEXED=pw~hex~made~up
APP_IMAGE=registry-mu77:5000/team/app
HSM_MODULE=hsm-mu77.corp.invalid
HANDLER_CLASS=zebrapkg.handlers.Thing
AUTH_CLASS_NAME=okapipkg.auth.Backend
LDAP_CLASS=class-mu7.corp.invalid
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.2
tok 'the installer installs over these shapes' 'exit 0' "exit $AG282_ST"
ag282_found 'a token without its scheme word' AUTH_HEADER 'tok-made-up-mu-1'
ag282_found 'a token behind a header name and its scheme word' OTEL_HEADERS 'otl-made-up-5566'
ag282_found 'the password inside a Basic header' BASIC_HEADER 'pw-basic-made-up'
ag282_clean 'a plain word after such a word is no token' 'finish the setup'
ag282_found 'a key without its name, in a list of keys' API_KEYS 'tok-made-up-22'
ag282_clean 'the plain name of such a key is no value' 'svc1 is up'
ag282_found 'a password without its name, in a list of users' BASIC_AUTH_USERS 'pw-made-up-2x'
ag282_found 'the key of one name:key under a name that says a key' API_KEY 'tok-made-up-99'
ag282_found 'the user name in that list' BASIC_AUTH_USERS 'bobmu'
ag282_found 'the password of user/password' NEO4J_AUTH 'neopw-made-up7'
ag282_found 'the default of a variable reference' DB 'fallback-made-up9'
ag282_found 'such a default inside an address' URL_DEF 'urldefault-made-up'
ag282_found 'the registry of an image behind a port' APP_IMAGE 'registry-mu77'
ag282_found 'a hostname under a name that ends in MODULE' HSM_MODULE 'hsm-mu77'
ag282_clean 'a class name is no server name' 'import zebrapkg and okapipkg'
ag282_found 'a hostname under a name that ends in CLASS' LDAP_CLASS 'class-mu7'
req AG-282.14
ag282_found 'an emoji as JSON escapes it' EMOJI 'pw\ud83d\ude00-made-up-x' 'pw😀-made-up-x'
ag282_found 'the same as Python escapes it' EMOJI 'pw\U0001F600-made-up-x' 'pw😀-made-up-x'
ag282_found 'a character written in hex' HEXED 'pw\x7ehex\x7emade\x7eup' 'pw~hex~made~up'

# --- whose tracking refs they are ---------------------------------------------------

ag282_machine owners
ag282_repo app
printf 'API_TOKEN=%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.8
tok 'the installer installs for the remotes' 'exit 0' "exit $AG282_ST"
for name in remote backup mirror; do ag282_env git init -q --bare "$AG282_HOME/$name.git"; done
ag282_in app git remote add origin "$AG282_HOME/remote.git"
ag282_in app git push -q origin main
ag282_passes 'a clean first push to origin'
# Written into the configuration: a newer git's `remote add` refuses the name.
ag282_do app config remote.origin/backup.url "$AG282_HOME/backup.git"
ag282_do app config remote.origin/backup.fetch '+refs/heads/*:refs/remotes/origin/backup/*'
ag282_from_start leak-one
ag282_commit one.txt "$AG282_TOKEN"
ag282_around origin/backup leak-one
ag282_in app git push -q origin leak-one
ag282_refused 'another remote'"'"'s branches are not this one'"'"'s because the names start alike' \
  'one.txt:1: API_TOKEN' "$AG282_TOKEN"
ag282_from_start backup/leak-two
ag282_commit two.txt "$AG282_TOKEN"
ag282_around origin backup/leak-two
ag282_in app git push -q origin/backup backup/leak-two
ag282_refused 'nor are this one'"'"'s the other'"'"'s' 'two.txt:1: API_TOKEN' "$AG282_TOKEN"
ag282_do app remote add mirror "$AG282_HOME/mirror.git"
ag282_do app config remote.mirror.fetch '+refs/heads/*:refs/remotes/origin/*'
ag282_from_start leak-three
ag282_commit three.txt "$AG282_TOKEN"
ag282_around mirror leak-three
ag282_in app git push -q origin leak-three
ag282_refused 'what another remote is fetched into origin'"'"'s names is not origin'"'"'s' \
  'three.txt:1: API_TOKEN' "$AG282_TOKEN"

# --- review of PR #285, round 4 ----------------------------------------------------
# Which names are read: a copy an editor keeps, and .env_NAME and .env-NAME.

ag282_machine naming
ag282_repo app
AG282_APP="$AG282_HOME/src/app"
printf 'BACKUP_TOKEN=backup-tilde-made-up\n' > "$AG282_APP/.env~"
printf 'PROD_BACKUP=prod-tilde-made-up\n' > "$AG282_APP/prod.env~"
printf 'AUTOSAVE_TOKEN=autosave-made-up\n' > "$AG282_APP/#.env#"
printf 'UNDER_TOKEN=under-made-up-token\n' > "$AG282_APP/.env_admin"
printf 'DASH_TOKEN=dash-made-up-token\n' > "$AG282_APP/.env-admin"
printf 'EXAMPLE_ONE=under-example-made-up\n' > "$AG282_APP/.env_example"
printf 'EXAMPLE_TWO=dash-example-made-up\n' > "$AG282_APP/.env-example"
printf '{\n  "development": {"CMD_TOKEN": "cmdrc-made-up-token", "DEBUG": true},\n  "db-rc.example.invalid": {"PORT_NUMBER": 5432}\n}\n' \
  > "$AG282_APP/.env-cmdrc"
printf '{"JSON_TOKEN": "json-made-up-token"}\n' > "$AG282_APP/.env.json"
printf 'module.exports = {\n  dev: { T: "script-made-up-token" }\n}\n' > "$AG282_APP/.env-cmdrc.js"
# A program that can be read as an .env file, unlike the one above: its name alone
# leaves it out.
printf 'export T=program-sh-made-up-token\n' > "$AG282_APP/.env-prod.sh"
printf 'export T=direnv-made-up-token\n' > "$AG282_APP/.envrc"
printf 'T=bak-made-up-token\n' > "$AG282_APP/prod.env.bak"
printf 'export const environment = {}\n' > "$AG282_APP/app.environment.ts"
printf 'T=local-made-up-token\n' > "$AG282_APP/prod.env.local"
printf 'TXT=text-name-made-up\n' > "$AG282_APP/.env.txt"
printf 'declare namespace N {\n  interface Env { T: string }\n}\n' > "$AG282_APP/process.env.d.ts"
printf 'T=prod-example-made-up\n' > "$AG282_APP/prod.env.example"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.9
tok 'the installer installs beside them' 'exit 0' "exit $AG282_ST"
ag282_found 'a backup of .env itself' BACKUP_TOKEN 'backup-tilde-made-up'
ag282_found 'a backup of a file that ends in .env' PROD_BACKUP 'prod-tilde-made-up'
ag282_found 'the copy emacs saves on its own' AUTOSAVE_TOKEN 'autosave-made-up'
ag282_found '.env_NAME' UNDER_TOKEN 'under-made-up-token'
ag282_found '.env-NAME' DASH_TOKEN 'dash-made-up-token'
ag282_clean 'an example file, whichever way it is joined' 'under-example-made-up dash-example-made-up prod-example-made-up'
ag282_clean 'a program under such a name, though it can be read as one' 'program-sh-made-up-token'
ag282_found 'a backup with its own ending' T 'bak-made-up-token'
ag282_found 'something before and after the name' T 'local-made-up-token'
ag282_found 'a name the brief asked for, whatever it ends with' TXT 'text-name-made-up'
ag282_found 'a setting of a .env file written as JSON' CMD_TOKEN 'cmdrc-made-up-token'
ag282_found 'and of one by the brief'"'"'s own name' JSON_TOKEN 'json-made-up-token'
ag282_scan 'db-rc.example.invalid'
tok 'a key of such a file that is an address is compared too' 'exit 10' "exit $AG282_ST"
ag282_write app a.txt 'nothing here'
ag282_in app git commit -q -m clean
ag282_passes 'and no such file stops a commit'
req AG-282.13
AG282_OUT=$(ag282_install); AG282_ST=$?
tok 'a trial run over them succeeds' 'exit 0' "exit $AG282_ST"
AG282_SAID=$(printf '%s\n' "$AG282_OUT" | awk 'index($0, "Left out") == 1 { f = 1; next } /^[^ ]/ { f = 0 } f' \
  | sed "s|$AG282_HOME/src/app/||g")
tok 'every file named like one that is not read is listed, with why' \
  '  .env-cmdrc.js (not in the .env form)
  .env-example (an example file)
  .env-prod.sh (not in the .env form)
  .env_example (an example file)
  .envrc (a name that is not read)
  process.env.d.ts (not in the .env form)
  prod.env.example (an example file)' "$AG282_SAID"

# --- a work tree inside another is searched once ------------------------------------

ag282_machine nested-trees
ag282_repo app
ag282_in app git worktree add -q "$AG282_HOME/src/app/trees/inner" -b inner
ag282_in app git worktree add -q "$AG282_HOME/beside/app-2" -b beside
ag282_in app git worktree add -q "$AG282_HOME/src/app/.git/logs/unreached" -b unreached
ag282_in app git worktree add -q "$AG282_HOME/src/app-2" -b twin
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.9
tok 'the installer installs over the work trees' 'exit 0' "exit $AG282_ST"
printf 'INNER_TOKEN=inner-tree-made-up\n' > "$AG282_HOME/src/app/trees/inner/fresh.env"
printf 'BESIDE_TOKEN=beside-tree-made-up\n' > "$AG282_HOME/beside/app-2/fresh.env"
printf 'UNREACHED_TOKEN=unreached-made-up\n' > "$AG282_HOME/src/app/.git/logs/unreached/fresh.env"
printf 'TWIN_TOKEN=twin-tree-made-up\n' > "$AG282_HOME/src/app-2/fresh.env"
ag282_write app a.txt 'inner-tree-made-up' 'beside-tree-made-up' 'unreached-made-up' 'twin-tree-made-up'
ag282_in app git commit -q -m a
ag282_refused 'a new file in a work tree inside this one' 'a.txt:1: INNER_TOKEN' inner-tree-made-up
ag282_refused 'in one beside it whose name begins the same' 'a.txt:4: TWIN_TOKEN' twin-tree-made-up
ag282_refused 'in one outside the folders' 'a.txt:2: BESIDE_TOKEN' beside-tree-made-up
ag282_refused 'in one the outer search does not go into' 'a.txt:3: UNREACHED_TOKEN' unreached-made-up
ag282_reset app
if [ "$(id -u)" != 0 ]; then
  mkdir -p "$AG282_HOME/src/app/trees/inner/closed"
  chmod 000 "$AG282_HOME/src/app/trees/inner/closed"
  ag282_write app a.txt clean
  ag282_in app git commit -q -m clean
  tok 'a folder of the inner tree is searched once' '1' \
    "$(printf '%s\n' "$AG282_OUT" | grep -c 'could not check: a folder cannot be searched: .*inner/closed')"
  chmod 700 "$AG282_HOME/src/app/trees/inner/closed"
  ag282_reset app
fi

# --- a comment where a value would be -------------------------------------------------

ag282_machine asides
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
DB_URL= # postgresql://ann-mu:pw-aside-made-up@db-7-aside.example.invalid/x
PAIR= # old: password=pair-aside-made-up
TOKEN_URL=  # get one at https://platform.docs-mu.invalid/api-keys
LOGIN_URL= # https://aside-user-mu:aside-pw-made-up@web-aside-mu.example.invalid/
QUERY_URL= # https://query-docs-mu.invalid/x?token=query-aside-made-up
CACHE= # redis://cache-aside-mu.example.invalid:6379
HINT= # example: DEBUG=true
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.5
tok 'the installer reads these comments' 'exit 0' "exit $AG282_ST"
ag282_found 'the password of an address in such a comment' DB_URL 'pw-aside-made-up'
ag282_found 'its server' DB_URL 'db-7-aside'
ag282_found 'a pair in such a comment' PAIR 'pair-aside-made-up'
ag282_clean 'a link to documentation is no address of ours' 'platform.docs-mu.invalid and the platform'
ag282_found 'a web address with a user and password' LOGIN_URL 'aside-pw-made-up'
ag282_found 'a secret in the query of a web address' QUERY_URL 'query-aside-made-up'
ag282_clean 'though not its server' 'query-docs-mu.invalid'
ag282_found 'the server of an address of another kind' CACHE 'cache-aside-mu'
ag282_clean 'a plain word of a pair in such a comment' 'it is true'

# --- review of PR #285, round 4, its addition ----------------------------------------
# A value is compared as a tool would read it, too.

ag282_machine readings
ag282_repo app
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
KEY_PLAIN=-----BEGIN PRIVATE KEY-----\nMIIEvQmadeupKEYlineONE\nqQ7madeupKEYlineTWO==\n-----END PRIVATE KEY-----
KEY_SINGLE='-----BEGIN PRIVATE KEY-----\nMIIEvQsingleKEYline33\n-----END PRIVATE KEY-----'
# KEY_OLD=-----BEGIN PRIVATE KEY-----\nMIIEvQcommentKEYline44\n-----END PRIVATE KEY-----
SHELLED=zq8\$made7Kd
QUOTED_SHELLED="zq9\`made\`9Kd"
PERCENTED=pw%40percent-made-up
COMPOSED=pa$$word-made-up-9
GO_DSN=ann9mu:zq8madeup7Kx@tcp(h9mu.example.invalid:3306)/db
EMPTY_HOST=ann8mu:zq8empty-host-pw@/db
SLASH_DSN=ann7mu/zq7slash-made-up@orahost-mu.example.invalid:1521/x
ACTION=actions/checkout@v4
SHELL_LETTER=zq9\nmade\tKd9x
ENVFILE
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.5
tok 'the installer installs over values a tool reads otherwise' 'exit 0' "exit $AG282_ST"
ag282_found 'a line of a key written unquoted with \n' KEY_PLAIN 'MIIEvQmadeupKEYlineONE'
ag282_found 'its second line' KEY_PLAIN 'qQ7madeupKEYlineTWO=='
ag282_found 'the same in single quotes' KEY_SINGLE 'MIIEvQsingleKEYline33'
ag282_found 'and commented out' KEY_OLD 'MIIEvQcommentKEYline44'
ag282_found 'a $ a shell needs escaped' SHELLED 'zq8$made7Kd'
ag282_found 'backquotes escaped between double quotes' QUOTED_SHELLED 'zq9`made`9Kd'
ag282_found 'letters a shell only takes the backslash off' SHELL_LETTER 'zq9nmadetKd9x'
ag282_found 'a percent-encoded value, written plainly' PERCENTED 'pw@percent-made-up'
ag282_found 'a $$ a compose file doubles, written plainly' COMPOSED 'pa$word-made-up-9'
req AG-282.2
ag282_found 'the password of a Go data source' GO_DSN 'zq8madeup7Kx'
ag282_found 'its server' GO_DSN 'h9mu.example.invalid'
ag282_found 'the password before an empty server' EMPTY_HOST 'zq8empty-host-pw'
ag282_found 'the password of user/password@server' SLASH_DSN 'zq7slash-made-up'
ag282_clean 'a version of an action is no password at a server' 'run checkout first'
key_file() { printf -- '-----BEGIN PRIVATE KEY-----\nMIIEvQmadeupKEYlineONE\n-----END PRIVATE KEY-----\n'; }
key_file > "$AG282_HOME/src/app/key.pem"
ag282_in app git add key.pem
ag282_in app git commit -q -m key
req AG-282.5
ag282_refused 'case E1: a key file of such a value' 'key.pem:2: KEY_PLAIN' MIIEvQmadeupKEYlineONE
unset -f key_file

# --- a linked folder in the repository itself ----------------------------------------

ag282_machine linked-here
ag282_repo app
ag282_env git init -q "$AG282_HOME/away"
mkdir -p "$AG282_HOME/elsewhere-conf"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.9
tok 'the installer installs beside a repository elsewhere' 'exit 0' "exit $AG282_ST"
printf 'LINKED_TOKEN=linked-here-made-up\n' > "$AG282_HOME/elsewhere-conf/.env"
ln -s "$AG282_HOME/elsewhere-conf" "$AG282_HOME/away/conf"
( cd "$AG282_HOME/away" && echo linked-here-made-up > a.txt && ag282_env git add a.txt )
AG282_OUT=$(cd "$AG282_HOME/away" && ag282_env git commit -q -m a 2>&1); AG282_ST=$?
ag282_refused 'a .env behind a link in the repository committed to' 'a.txt:1: LINKED_TOKEN' linked-here-made-up

# --- what the addition's F asked ------------------------------------------------------

ag282_machine addition
ag282_repo app
printf 'API_TOKEN=%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.6
tok 'the installer installs for these' 'exit 0' "exit $AG282_ST"
ag282_write app x.txt one '' two
ag282_do app commit -q -m base
ag282_write app x.txt one '' "$AG282_TOKEN" two
ag282_do app config diff.suppressBlankEmpty true
ag282_in app env GIT_DIFF_OPTS=--unified=5 git commit -q -m more
ag282_refused 'a diff setting of the environment hides no line' 'x.txt:3: API_TOKEN' "$AG282_TOKEN"
ag282_do app config --unset diff.suppressBlankEmpty
ag282_fresh
req AG-282.7
ag282_env git init -q "$AG282_HOME/src/libsrc"
ag282_env git -C "$AG282_HOME/src/libsrc" -c core.hooksPath=/dev/null commit -q --allow-empty -m one
ag282_do app -c protocol.file.allow=always submodule add -q "$AG282_HOME/src/libsrc" a-lib
ag282_write app z.txt "$AG282_TOKEN" kept
ag282_do app commit -q -m leaked
ag282_env git -C "$AG282_HOME/src/app/a-lib" -c core.hooksPath=/dev/null commit -q --allow-empty -m two
ag282_do app add a-lib
ag282_write app z.txt kept
ag282_do app config diff.submodule log
ag282_in app env GIT_EDITOR=true git commit -q -v -e -m 'take it out'
ag282_passes 'commit -v where a submodule'"'"'s log comes first below the scissors line'
ag282_do app config --unset diff.submodule
ag282_env git init -q --bare "$AG282_HOME/remote.git"
ag282_in app git remote add origin "$AG282_HOME/remote.git"
ag282_around origin main
ag282_from_start tagged-merge
ag282_commit m.txt clean
req AG-282.8
ag282_merged() {  # ag282_merged <tagger address> <tag message> -- a commit that carries a merged signed tag
  ( cd "$AG282_HOME/src/app" && printf 'tree %s\nparent %s\nauthor f <f@example.invalid> 0 +0000\ncommitter f <f@example.invalid> 0 +0000\nmergetag object %s\n type commit\n tag v9\n tagger T <%s> 0 +0000\n \n %s\n\nwork\n' \
      "$(ag282_env git rev-parse 'HEAD^{tree}')" "$(ag282_env git rev-parse HEAD)" "$(ag282_env git rev-parse HEAD)" "$1" "$2" \
    | ag282_env git hash-object -t commit -w --stdin )
}
ag282_in app git push -q origin "$(ag282_merged "$AG282_TOKEN" release):refs/heads/tag-one"
ag282_passes 'the address of a merged tag'"'"'s tagger is left out, as a tagger is'
ag282_in app git push -q origin "$(ag282_merged someone@example.invalid "about $AG282_TOKEN"):refs/heads/tag-two"
ag282_refused 'the message of a merged tag is compared' 'header: API_TOKEN' "$AG282_TOKEN"
req AG-282.11
mkdir -p "$AG282_HOME/src/$AG282_TOKEN"
if [ "$(id -u)" != 0 ]; then
  chmod 000 "$AG282_HOME/src/$AG282_TOKEN"
  touch -d '2000-01-01' "$AG282_HOME/.agent-guards/files.json"
  ag282_scan 'clean'
  ag282_await test -e "$AG282_HOME/.agent-guards/refresh.failed"
  lacks 'the record of a failed refresh names no folder that holds a value' \
    "$(cat "$AG282_HOME/.agent-guards/refresh.failed" 2>/dev/null)" "$AG282_TOKEN"
  chmod 700 "$AG282_HOME/src/$AG282_TOKEN"
fi
rmdir "$AG282_HOME/src/$AG282_TOKEN"
req AG-282.10
ag282_write app ok.txt clean
ag282_tries
ag282_await test ! -e "$AG282_HOME/.agent-guards/refresh.failed"
ag282_await test ! -e "$AG282_HOME/.agent-guards/refresh.due"
touch -d '2000-01-01' "$AG282_HOME/.agent-guards/refresh.due"
flock "$AG282_HOME/.agent-guards/refresh.lock" sleep 8 &
AG282_HOLDER=$!
sleep 1
ag282_tries
ag282_passes 'a refresh that runs long is not one that never came'
wait "$AG282_HOLDER"

# --- review of PR #285, round 5: what round 4 read too much of ----------------------

ag282_machine narrowed
ag282_repo app
ag282_repo other
cat > "$AG282_HOME/src/app/.env" <<'ENVFILE'
PROJECT=acme-prod-4711
SECOND_PROJECT=acme-two-4712
APP_IMAGE=postgres-mu/server-mu@sha256:9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08
YT=https://www.youtube-mu.example/@acme
PORTED=https://api-mu.exampleword.io:443/@scope
COMPOSE=postgres://${DB_USER:-app-mu}:${DB_PASSWORD:-pw-default-mu9}@${DB_HOST:-localhost}/db
BANNER=welcome\neveryone
ENVFILE
printf '{"acme-prod-4711": "tok-abcdefgh12", "log.level.root": "verbose-mu-level"}\n' \
  > "$AG282_HOME/src/other/.env.json"
printf 'acme-two-4712=some-made-up-value\n' > "$AG282_HOME/src/other/prod.env.bak"
printf ':root {\n  --accent: teal;\n}\n' > "$AG282_HOME/src/app/theme.env.css"
printf 'exports[`renders`] = `\n<div>\n`;\n' > "$AG282_HOME/src/app/x.env.snap"
ln -s /nowhere/made-up "$AG282_HOME/src/app/y.env.lock"
printf 'A=1\n' > "$AG282_HOME/src/app/closed.env.bak"
[ "$(id -u)" = 0 ] || chmod 000 "$AG282_HOME/src/app/closed.env.bak"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.9
tok 'the installer installs beside files it cannot read under names nobody asked for' 'exit 0' "exit $AG282_ST"
ag282_write app a.txt clean
ag282_in app git commit -q -m clean
ag282_passes 'and no such file stops a commit'
req AG-282.4
ag282_found 'a JSON key that only looks like a name switches nothing off' PROJECT \
  'see acme-prod-4711 now' acme-prod-4711
ag282_found 'nor does a name from a file nobody asked for' SECOND_PROJECT 'see acme-two-4712 now' acme-two-4712
req AG-282.2
ag282_clean 'an image and its digest are no user and password' 'start postgres-mu and server-mu'
ag282_clean 'the path behind a handle makes no domain a project id' 'https://docs.example.com/page'
ag282_clean 'nor does a port before such a path' 'an exampleword.io thing'
ag282_clean 'a reference with a default is still a reference' 'set ${DB_USER} and ${DB_HOST}'
ag282_found 'its default is still a value' COMPOSE 'pw-default-mu9'
req AG-282.5
ag282_clean 'a plain word behind an unquoted \n is no value of its own' 'everyone is here'
ag282_clean 'a dotted key of plain words is no value' 'log.level.root'
req AG-282.13
AG282_OUT=$(ag282_install); AG282_ST=$?
AG282_SAID=$(printf '%s\n' "$AG282_OUT" | awk 'index($0, "Left out") == 1 { f = 1; next } /^[^ ]/ { f = 0 } f' \
  | sed "s|$AG282_HOME/src/app/||g")
holds 'the trial run lists what it could not read' "$AG282_SAID" '  theme.env.css (cannot be read as an .env file)'
holds 'each of them' "$AG282_SAID" '  x.env.snap (cannot be read as an .env file)'
lacks 'and does not say it would compare them' \
  "$(printf '%s\n' "$AG282_OUT" | awk 'index($0, ".env files that would") == 1 { f = 1; next } /^[^ ]/ { f = 0 } f')" \
  'theme.env.css'
[ "$(id -u)" = 0 ] || chmod 600 "$AG282_HOME/src/app/closed.env.bak"

# --- behind a link that leaves the work tree ------------------------------------------

ag282_machine outward
ag282_repo app
ag282_env git init -q "$AG282_HOME/away"
mkdir -p "$AG282_HOME/elsewhere-data/closed" "$AG282_HOME/elsewhere-data/broken"
printf 'not a setting line\n' > "$AG282_HOME/elsewhere-data/broken/.env"
printf 'FAR_AWAY=far-behind-made-up\n' > "$AG282_HOME/elsewhere-data/.env"
ln -s "$AG282_HOME/elsewhere-data" "$AG282_HOME/away/data"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.10
tok 'the installer installs for the link that leaves' 'exit 0' "exit $AG282_ST"
( cd "$AG282_HOME/away" && echo clean > a.txt && ag282_env git add a.txt )
if [ "$(id -u)" != 0 ]; then chmod 000 "$AG282_HOME/elsewhere-data/closed"; fi
AG282_OUT=$(cd "$AG282_HOME/away" && ag282_env git commit -q -m a 2>&1); AG282_ST=$?
ag282_passes 'what cannot be read behind such a link refuses nothing'
if [ "$(id -u)" != 0 ]; then
  holds 'and a closed folder there is named' "$AG282_OUT" \
    'behind a link that leaves this work tree, a folder cannot be searched: '
fi
holds 'so is a file that cannot be parsed there' "$AG282_OUT" 'broken/.env, line 1'
( cd "$AG282_HOME/away" && echo far-behind-made-up > b.txt && ag282_env git add b.txt )
AG282_OUT=$(cd "$AG282_HOME/away" && ag282_env git commit -q -m b 2>&1); AG282_ST=$?
ag282_refused 'what can be read there is still compared' 'b.txt:1: FAR_AWAY' far-behind-made-up
[ "$(id -u)" = 0 ] || chmod 700 "$AG282_HOME/elsewhere-data/closed"
# The repository's own file behind a link of its own is not passed over.
ln -s "$AG282_HOME/elsewhere-data/broken/.env" "$AG282_HOME/away/own.env"
AG282_OUT=$(cd "$AG282_HOME/away" && ag282_env git commit -q -m c 2>&1); AG282_ST=$?
ag282_refused 'a link of the work tree to a broken file still refuses' 'own.env, line 1'

# --- the repository's own hooks ---------------------------------------------------

requirement AG-282.12 <<'REQ'
- text: Every hook git knows is passed on to the repository's own
  `.git/hooks`, after the check, with its arguments, its standard input and its
  exit status, in a linked work tree too; a refusal by it still refuses. A
  repository without one behaves as before, a push into a checked-out branch
  with `receive.denyCurrentBranch=updateInstead` included.
- from: AG-282
- kind: defect-refusing
- status: active
REQ
shape_pin 'AG-282.12'

ag282_machine chain
ag282_repo app
printf 'API_TOKEN=%s\n' "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --apply); AG282_ST=$?
req AG-282.12
tok 'the installer installs for the hooks passed on' 'exit 0' "exit $AG282_ST"
AG282_GUARD="$AG282_HOME/.agent-guards"
# git help githooks, git 2.43.
AG282_HOOKS='applypatch-msg pre-applypatch post-applypatch pre-commit pre-merge-commit
  prepare-commit-msg commit-msg post-commit pre-rebase post-checkout post-merge pre-push
  pre-receive update proc-receive post-receive post-update reference-transaction
  push-to-checkout pre-auto-gc post-rewrite sendemail-validate fsmonitor-watchman
  p4-changelist p4-prepare-changelist p4-post-changelist p4-pre-submit post-index-change'
tok 'a hook is installed under every one of those names, and no other' \
  "$(printf '%s\n' $AG282_HOOKS | LC_ALL=C sort)" "$(ls "$AG282_GUARD/hooks" | LC_ALL=C sort)"
echo 'a clean message' > "$AG282_HOME/message"
# ag282_hook <dir> <name> -- the installed hook run as git would: arguments and stdin
ag282_hook() {
  local dir=$1 name=$2 first='first argument' input='line one of stdin
line two of stdin
'
  case $name in
    commit-msg) first="$AG282_HOME/message" ;;
    # What git hands pre-push for a deletion, which the check passes.
    pre-push) input="(delete) $(printf '%040d' 0) refs/heads/x $(printf '%040d' 1)
" ;;
  esac
  : > "$AG282_HOME/record"
  AG282_OUT=$(cd "$dir" && printf '%s' "$input" \
    | ag282_env "$AG282_GUARD/hooks/$name" "$first" 'second  argument' 2>&1)
  AG282_ST=$?
  AG282_WANT=$(printf '%s|second  argument|\n%s' "$first" "$input")
}
ag282_in app git worktree add -q "$AG282_HOME/tree" -b tree
for name in $AG282_HOOKS; do
  printf '#!/bin/sh\n{ printf "%%s|" "$@"; echo; cat; } > "%s"\nexit 7\n' "$AG282_HOME/record" \
    > "$AG282_HOME/src/app/.git/hooks/$name"
  chmod +x "$AG282_HOME/src/app/.git/hooks/$name"
  for dir in "$AG282_HOME/src/app" "$AG282_HOME/tree"; do
    ag282_hook "$dir" "$name"
    if [ "$AG282_ST" = 7 ] && [ "$(cat "$AG282_HOME/record")" = "$AG282_WANT" ]; then
      pass refuse '%s passed on from %s: arguments, stdin and exit status' "$name" "${dir##*/}"
    else
      fail refuse '%s from %s: exit=%s\n         recorded |%s|\n         said |%s|' \
        "$name" "${dir##*/}" "$AG282_ST" "$(cat "$AG282_HOME/record")" "$AG282_OUT"
    fi
  done
  rm -f "$AG282_HOME/src/app/.git/hooks/$name"
  ag282_hook "$AG282_HOME/src/app" "$name"
  AG282_EXPECT=0
  [ "$name" = proc-receive ] && AG282_EXPECT=1
  [ "$name" = push-to-checkout ] && continue
  if [ "$AG282_ST" = "$AG282_EXPECT" ]; then
    pass permit '%s with no hook of its own: exit %s' "$name" "$AG282_ST"
  else
    fail permit '%s with no hook of its own: exit=%s\n         said |%s|' "$name" "$AG282_ST" "$AG282_OUT"
  fi
done
# Through git: a refusal by the repository's own hook still refuses, its check
# comes after the guard's, and it runs in a linked work tree.
printf '#!/bin/sh\necho "own hook ran" >&2\nexit 1\n' > "$AG282_HOME/src/app/.git/hooks/pre-commit"
chmod +x "$AG282_HOME/src/app/.git/hooks/pre-commit"
ag282_write app a.txt clean
ag282_in app git commit -q -m clean
tok 'a commit the own hook refuses' 'exit 1' "exit $AG282_ST"
holds 'and it is the own hook that refused it' "$AG282_OUT" 'own hook ran'
( cd "$AG282_HOME/tree" && echo clean > t.txt && ag282_env git add t.txt )
AG282_OUT=$(cd "$AG282_HOME/tree" && ag282_env git commit -q -m clean 2>&1); AG282_ST=$?
tok 'and in a linked work tree' 'exit 1' "exit $AG282_ST"
ag282_write app a.txt "$AG282_TOKEN"
ag282_in app git commit -q -m leaking
ag282_refused 'the guard'"'"'s check comes first' 'a.txt:1: API_TOKEN' "$AG282_TOKEN"
lacks 'and the own hook is not run after it refused' "$AG282_OUT" 'own hook ran'
# A link from the repository's hooks back to the guard's does not run it forever.
ln -sf "$AG282_GUARD/hooks/pre-commit" "$AG282_HOME/src/app/.git/hooks/pre-commit"
ag282_write app a.txt clean
ag282_in app timeout 60 git commit -q -m clean
ag282_passes 'a repository hook that is the guard'"'"'s own is not run again'
rm -f "$AG282_HOME/src/app/.git/hooks/pre-commit"
# A hook that is not executable is not run, as git does not.
printf '#!/bin/sh\nexit 1\n' > "$AG282_HOME/src/app/.git/hooks/pre-commit"
chmod -x "$AG282_HOME/src/app/.git/hooks/pre-commit"
ag282_write app a.txt cleaner
ag282_in app git commit -q -m clean
ag282_passes 'an own hook that is not executable'
rm -f "$AG282_HOME/src/app/.git/hooks/pre-commit"

# A bare repository runs its own hooks too, on a push into it.
ag282_env git init -q --bare "$AG282_HOME/bare.git"
printf '#!/bin/sh\necho "own pre-receive" >&2\nexit 1\n' > "$AG282_HOME/bare.git/hooks/pre-receive"
chmod +x "$AG282_HOME/bare.git/hooks/pre-receive"
ag282_in app git push -q "$AG282_HOME/bare.git" main
holds 'a bare repository'"'"'s own hook refuses a push into it' "$AG282_OUT" 'own pre-receive'

# A newer git runs reference-transaction from git init, before there is a HEAD
# and while git itself says there is no repository. GIT_DIR says where it is.
mkdir -p "$AG282_HOME/unmade/.git/hooks"
ag282_unmade() {  # AG282_ST -- the installed hook, run as git init runs it
  AG282_OUT=$(cd "$AG282_HOME/unmade" \
    && ag282_env GIT_DIR="$AG282_HOME/unmade/.git" "$AG282_GUARD/hooks/reference-transaction" preparing 2>&1 </dev/null)
  AG282_ST=$?
}
ag282_unmade
ag282_passes 'a repository that is still being made'
printf '#!/bin/sh\nexit 7\n' > "$AG282_HOME/unmade/.git/hooks/reference-transaction"
chmod +x "$AG282_HOME/unmade/.git/hooks/reference-transaction"
ag282_unmade
tok 'and a hook it already has is run' 'exit 7' "exit $AG282_ST"

# push-to-checkout changes what git does by being there.
ag282_env git init -q "$AG282_HOME/target"
ag282_env git -C "$AG282_HOME/target" config receive.denyCurrentBranch updateInstead
ag282_env git clone -q "$AG282_HOME/target" "$AG282_HOME/src/source" 2>/dev/null
( cd "$AG282_HOME/src/source" && echo one > f && echo same > g && ag282_env git add f g \
    && ag282_env git commit -q -m one )
ag282_in source git push -q origin main
ag282_passes 'a push into the checked-out branch of an empty repository'
tok 'and its work tree is updated' 'one' "$(cat "$AG282_HOME/target/f" 2>/dev/null)"
( cd "$AG282_HOME/src/source" && echo two > f && ag282_env git add f && ag282_env git commit -q -m two )
ag282_in source git push -q origin main
ag282_passes 'a push into a checked-out branch'
tok 'and its work tree is updated again' 'two' "$(cat "$AG282_HOME/target/f" 2>/dev/null)"
( cd "$AG282_HOME/src/source" && echo three > f && ag282_env git add f && ag282_env git commit -q -m three )
echo changed > "$AG282_HOME/target/g"
ag282_in source git push -q origin main
tok 'a work tree with unstaged changes refuses the push' 'exit 1' "exit $AG282_ST"
tok 'and keeps them' 'changed' "$(cat "$AG282_HOME/target/g")"
ag282_env git -C "$AG282_HOME/target" add g
ag282_in source git push -q origin main
tok 'staged changes refuse it too' 'exit 1' "exit $AG282_ST"
ag282_env git -C "$AG282_HOME/target" reset -q --hard
printf '#!/bin/sh\necho "own push-to-checkout" >&2\nexit 1\n' > "$AG282_HOME/target/.git/hooks/push-to-checkout"
chmod +x "$AG282_HOME/target/.git/hooks/push-to-checkout"
ag282_in source git push -q origin main
tok 'a repository with its own push-to-checkout has it run' 'exit 1' "exit $AG282_ST"
holds 'and it is that hook that spoke' "$AG282_OUT" 'own push-to-checkout'

# --- the installer -------------------------------------------------------------------

requirement AG-282.13 <<'REQ'
- text: The installer's trial run changes nothing and says what would be
  compared: the files found, those left out and why, those in the home folder
  outside the configured folders, the settings and parts too short to compare,
  what is not compared under a harmless key or as plain words, the settings
  whose values already occur in tracked files, the repositories whose tracked
  files it could not list, and those with a `core.hooksPath` of their own, naming
  settings and keys and never values, whatever bytes a path holds. `--apply`
  refuses, and changes nothing, while the computer-wide `core.hooksPath` is
  something else or a file cannot be read or parsed; it claims no full coverage
  while a repository sets its own; run again it changes nothing when nothing is
  new, and it updates what is installed.
  A file named like an `.env` file and not read is listed among those left out.
- from: AG-282
- kind: defect-permitting
- status: active
- direction: static: it drives the installer and reads what it prints and the
  files it writes, not a verdict of a hook
REQ
shape_pin 'AG-282.13:static'

ag282_machine installing
ag282_repo app
ag282_repo other
ag282_repo left
printf 'API_TOKEN=%s\nSHORT=q7z\nBLANK=\nDB_URL=postgresql://zq:made-up-password@tracked-host-mu.example.invalid/x\n' \
  "$AG282_TOKEN" > "$AG282_HOME/src/app/.env"
printf 'CACHE_IP=192.168.100.200:6379\n' >> "$AG282_HOME/src/app/.env"
printf 'X=1\n' > "$AG282_HOME/src/app/.env.example"
printf 'LEFT=left-made-up-token\n' > "$AG282_HOME/src/left/.env"
printf 'HOMELY=home-made-up-token\n' > "$AG282_HOME/outside.env"
printf 'X=1\n' > "$AG282_HOME/.env.example"
( cd "$AG282_HOME/src/other" && printf 'token = %s\nhost = tracked-host-mu\n' "$AG282_TOKEN" > seen.py \
    && ag282_env git add seen.py && ag282_env git commit -q -m seen )
ag282_env git -C "$AG282_HOME/src/other" config core.hooksPath .githooks
ag282_env git init -q "$AG282/installing/away"
ag282_env git -C "$AG282/installing/away" config core.hooksPath .elsewhere
ln -s "$AG282/installing/away" "$AG282_HOME/src/linked-repo"
ag282_env git init -q "$AG282_HOME/outer"
ag282_env git -C "$AG282_HOME/outer" config core.hooksPath .outer
ag282_repo unlisted
printf 'no index\n' > "$AG282_HOME/src/unlisted/.git/index"
ag282_tree() {  # every file and folder of the made-up computer, with its content's checksum
  ( cd "$AG282_HOME" && find . -printf '%y %m %p\n' && find . -type f -exec cksum {} + ) | LC_ALL=C sort
}
AG282_TREE=$(ag282_tree)
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --exclude "$AG282_HOME/src/left"); AG282_ST=$?
req AG-282.13
tok 'a trial run succeeds' 'exit 0' "exit $AG282_ST"
tok 'and changes nothing' "$AG282_TREE" "$(ag282_tree)"
# ag282_section <heading> -- the lines the report has under it
ag282_section() {
  printf '%s\n' "$AG282_OUT" | awk -v h="$1" 'index($0, h) == 1 { f = 1; next } /^[^ ]/ { f = 0 } f' \
    | sed "s|$AG282_HOME|<home>|g"
}
tok 'it names the .env files found' '  <home>/src/app/.env' "$(ag282_section '.env files that would be compared')"
tok 'those left out' '  <home>/src/app/.env.example (an example file)
  <home>/src/left/.env (excluded)' "$(ag282_section 'Left out')"
tok 'those in the home folder outside the folders' '  <home>/outside.env' \
  "$(ag282_section 'In the home folder, outside the folders')"
# The labels of an IP address are no parts, which only this list can show.
req AG-282.2 AG-282.13
tok 'what is too short to compare, and what is empty' '  BLANK: value, empty
  DB_URL: user
  SHORT: value' "$(ag282_section 'Too short to compare')"
req AG-282.13
tok 'the settings whose values are in tracked files, one of them by a part alone' \
  '  API_TOKEN (value): <home>/src/other/seen.py
  DB_URL (first label of the server name): <home>/src/other/seen.py' \
  "$(ag282_section 'Already in tracked files')"
tok 'and the repositories that set their own core.hooksPath, one reached through a link' \
  '  <home>/outer: .outer
  <home>/src/linked-repo: .elsewhere
  <home>/src/other: .githooks' \
  "$(ag282_section 'Repositories with a core.hooksPath of their own')"
tok 'and those whose tracked files git would not list' '  <home>/src/unlisted' \
  "$(ag282_section 'Repositories whose tracked files could not be listed')"
printf 'ODD=1\n' > "$AG282_HOME/src/app/$(printf 'odd\377').env"
AG282_OUT=$(ag282_env PYTHONIOENCODING=utf-8:strict python3 "$HOOKS/env-guard/install.py" \
  --folder "$AG282_HOME/src" 2>&1); AG282_ST=$?
tok 'a path that is not UTF-8 does not end the trial run' 'exit 0' "exit $AG282_ST"
holds 'and it is listed' "$AG282_OUT" 'odd\udcff.env'
rm "$AG282_HOME/src/app/$(printf 'odd\377').env"
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --exclude "$AG282_HOME/src/left"); AG282_ST=$?
ag282_leak 'the trial run' "$AG282_TOKEN" q7z made-up-password tracked-host-mu left-made-up-token \
  home-made-up-token

AG282_OUT=$(ag282_install --folder "$AG282_HOME/src" --exclude "$AG282_HOME/src/left" --apply); AG282_ST=$?
tok 'with --apply it installs' 'exit 0' "exit $AG282_ST"
holds 'and says which repository it does not cover' "$AG282_OUT" "NOT covered: $AG282_HOME/src/other"
lacks 'and claims no full coverage' "$AG282_OUT" 'Every repository found is covered'
tok 'it sets the computer-wide core.hooksPath' "$AG282_HOME/.agent-guards/hooks" \
  "$(ag282_env git config --global core.hooksPath)"
tok 'and installs copies, which outlive the folder they came from' '' \
  "$(find "$AG282_HOME/.agent-guards" -type l)"
AG282_TREE=$(ag282_tree)
AG282_OUT=$(ag282_install --apply); AG282_ST=$?
tok 'a second run succeeds' 'exit 0' "exit $AG282_ST"
holds 'says that nothing changed' "$AG282_OUT" 'Nothing changed'
tok 'and changes nothing' "$AG282_TREE" "$(ag282_tree)"
echo '# old' >> "$AG282_HOME/.agent-guards/envhook.py"
AG282_OUT=$(ag282_install --apply)
tok 'a run over an older program replaces it' \
  "$(cksum < "$HOOKS/env-guard/envhook.py")" "$(cksum < "$AG282_HOME/.agent-guards/envhook.py")"
ag282_env git -C "$AG282_HOME/src/other" config --unset core.hooksPath
ag282_env git -C "$AG282_HOME/outer" config --unset core.hooksPath
rm "$AG282_HOME/src/linked-repo"
AG282_OUT=$(ag282_install --apply)
holds 'with no repository of its own hooks it says they are covered' "$AG282_OUT" \
  'Every repository found is covered'
AG282_TREE=$(ag282_tree)
AG282_OUT=$(ag282_install --folder "$AG282_HOME/elsewhere" --apply); AG282_ST=$?
tok 'a --folder once the settings are there is refused' 'exit 1' "exit $AG282_ST"
tok 'and changes nothing' "$AG282_TREE" "$(ag282_tree)"

# Refusals, each on a computer it has not installed on.
ag282_refuses() {  # ag282_refuses <label> <what it names> [option]...
  local label=$1 names=$2
  shift 2
  AG282_TREE=$(ag282_tree)
  AG282_OUT=$(ag282_install "$@"); AG282_ST=$?
  tok "$label: refused" 'exit 1' "exit $AG282_ST"
  holds "$label: and says why" "$AG282_OUT" "$names"
  tok "$label: nothing is changed" "$AG282_TREE" "$(ag282_tree)"
}
ag282_machine taken
ag282_repo app
ag282_env git config --global core.hooksPath "$AG282_HOME/my-hooks"
ag282_refuses 'a computer-wide core.hooksPath of someone else' 'core.hooksPath is already set' \
  --folder "$AG282_HOME/src" --apply
ag282_machine broken
ag282_repo app
printf 'nonsense made-up line\n' > "$AG282_HOME/src/app/.env"
ag282_refuses 'a file that cannot be parsed' 'src/app/.env, line 1' --folder "$AG282_HOME/src" --apply
lacks 'without the line' "$AG282_OUT" 'nonsense'
AG282_OUT=$(ag282_install --folder "$AG282_HOME/src"); AG282_ST=$?
holds 'and the trial run names it' "$(ag282_section 'Cannot be checked')" 'src/app/.env, line 1'
ag282_refuses 'a configured folder that is missing' 'a configured folder is missing' \
  --folder "$AG282_HOME/nowhere" --apply
ag282_refuses 'no folder named' 'name the folders' --apply
req AG-282.8
tok 'every fixture step that ran without the hook succeeded' '' "$AG282_BROKEN"
sourced_to_end
