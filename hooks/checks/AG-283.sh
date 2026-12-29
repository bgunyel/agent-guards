#!/bin/bash
# THE ISSUE FILE OF AG-283: a pull request whose files name a real database
# server fails a check on GitHub, and the log does not show the name.
#
# WHAT IS DRIVEN is tools/check-servers.sh, in fixture repositories, each
# committed and read back from git's objects; the run step of
# .github/workflows/server-check.yml, taken out of the file and run with a
# stand-in sudo; and tools/opt-in.sh, by the fixtures AG-250 wrote for it.
#
# EVERY SERVER NAME HERE IS MADE UP AND BUILT FROM PARTS, so that no line of
# this file holds one whole: `$o` is a dot and `$h` a hyphen, and the check
# reads a `$` as a placeholder. The check runs on this repository itself, with
# no exceptions, so a name written out here fails it. The region is made up
# too, since a pooler's name with a real region can be a real server.

section "=== issue AG-283: no file of a commit names a real database server ==="

AG283="$FIXTURES/ag283"
mkdir -p "$AG283"
o=. h=-
AG283_R=zz${h}north${h}9
AG283_IO=acme${h}made${h}up${o}io
AG283_HOST=db${o}$AG283_IO
AG283_NEON_ID=ep${h}quiet${h}made${h}a1b2c3d4
AG283_NEON=$AG283_NEON_ID$o$AG283_R${o}aws${o}neon${o}tech
AG283_RENDER_ID=dpg${h}cmadeup0123456789abc${h}a
AG283_REF=qzjwkvmprojmadeupxyz
AG283_POOLER=aws${h}0${h}$AG283_R
AG283_UUID=c0ffee00-1111-2222-3333-444455556666
# A first label of a made-up name.
AG283_M=made${h}up
# An address whose server is a private one.
AG283_PRIVATE=redis://10${o}9${o}9${o}9
AG283_RDS=mydb-made-up${o}c1a2b3d4e5f6${o}$AG283_R${o}rds${o}amazonaws${o}com

AG283_OUT= AG283_ERR= AG283_ST=
AG283_BROKEN=

ag283_git() {  # ag283_git <name> <git argument>...
  local d="$AG283/$1"
  shift
  ag250_isolated git -C "$d" "$@"
}
ag283_repo() {  # ag283_repo <name> -- an empty repository
  rm -rf -- "$AG283/$1"
  mkdir -p "$AG283/$1"
  ag283_git "$1" init -q -b main || AG283_BROKEN="$AG283_BROKEN|init $1"
}
ag283_file() {  # ag283_file <name> <path> <line>...
  local f="$AG283/$1/$2"
  mkdir -p "${f%/*}"
  shift 2
  printf '%s\n' "$@" > "$f"
}
ag283_commit() {  # ag283_commit <name> -- everything, ignored files included
  ag283_git "$1" add -A -f && ag250_commit "$AG283/$1" --allow-empty \
    || AG283_BROKEN="$AG283_BROKEN|commit $1"
}
# AG283_OUT, AG283_ERR and AG283_ST of the check, run by a person's command.
ag283_run() {  # ag283_run <name> [commit]
  AG283_OUT=$(bash "$HOOKS/tools/check-servers.sh" "$AG283/$1" "${@:2}" 2>"$AG283/err" </dev/null)
  AG283_ST=$?
  AG283_ERR=$(< "$AG283/err")
}
# THE SHARED LEAK CHECK. Neither a name nor its first part is in what was
# printed, on stdout or stderr, in any case. The workflow's step summary is that
# text too, which its own run step is asked about further down.
ag283_leak() {  # ag283_leak <label> <name>...
  local label=$1 name part bad= text
  shift
  text="$AG283_OUT
$AG283_ERR"
  for name in "$@"; do
    part=${name%%.*}
    for part in "$name" "$part"; do
      [ "${#part}" -gt 3 ] || continue
      printf '%s' "$text" | grep -qiF -- "$part" && bad="$bad $part"
    done
  done
  if [ -z "$bad" ]; then
    pass refuse '%s: the name is nowhere in the output' "$label"
  else
    fail refuse '%s: the name is shown:%s\n%s' "$label" "$bad" "$text"
  fi
}
# ag283_finds <label> <where> <rule> -- of the last run: a finding at that place,
# by that rule, and the run failed as found.
ag283_finds() {
  local line="found  $2  rule $3:"
  if [ "$AG283_ST" = 1 ] && printf '%s\n' "$AG283_OUT" | grep -qF -- "$line"; then
    pass refuse 'found    %s' "$1"
  else
    fail refuse '%s\n         wanted exit 1 and |%s|, got exit=%s\n         it said |%s|' \
      "$1" "$line" "$AG283_ST" "$AG283_OUT"
  fi
}
# ag283_silent <label> <where> -- of the last run: the run read its files and
# found nothing there.
ag283_silent() {
  if [[ $AG283_ST =~ ^[01]$ && $AG283_OUT == *' files read, '* ]] \
     && ! printf '%s\n' "$AG283_OUT" | grep -qF -- "found  $2"; then
    pass permit 'passes   %s' "$1"
  else
    fail permit '%s\n         wanted no finding at |%s|, got exit=%s\n         it said |%s|' \
      "$1" "$2" "$AG283_ST" "$AG283_OUT"
  fi
}

# MANY LINES, ONE RUN. Each case is a file of one line in one repository.
AG283_CASES=() AG283_NAMES=()
ag283_case() {  # ag283_case <1|2|-> <label> <line> [name]... -- the rule it breaks, or - to pass
  AG283_CASES+=("$1"$'\t'"$2"$'\t'"$3")
  shift 3
  AG283_NAMES+=("$@")
}
ag283_batch() {  # ag283_batch <name> <label of the whole> -- commit the cases, run once, judge each
  local i=0 row rule label line file
  ag283_repo "$1"
  for row in "${AG283_CASES[@]}"; do
    i=$((i + 1))
    ag283_file "$1" "c/$i" "${row##*$'\t'}"
  done
  ag283_commit "$1"
  ag283_run "$1"
  i=0
  for row in "${AG283_CASES[@]}"; do
    i=$((i + 1))
    IFS=$'\t' read -r rule label line <<< "$row"
    if [ "$rule" = - ]; then
      ag283_silent "$label" "c/$i:"
    else
      ag283_finds "$label" "c/$i:1" "$rule"
    fi
  done
  [ "${#AG283_NAMES[@]}" -eq 0 ] || ag283_leak "$2" "${AG283_NAMES[@]}"
  AG283_CASES=() AG283_NAMES=()
}

# --- rule 1: an address ------------------------------------------------------

requirement AG-283.2 <<'REQ'
- text: A connection address of `postgres`, `postgresql`, `mysql`, `mariadb`,
  `mongodb`, `redis`, `rediss`, `amqp` or `amqps`, with a driver suffix or
  without, in any letter case and behind a prefix such as `jdbc:`, fails when a
  server it names looks real. Every server counts: each of a list separated by
  commas, each given as `?host=` or `&host=`, and the one behind a password
  that holds a quote, a bracket, a `#`, a slash, a letter outside ASCII, a
  placeholder or a default, however long. A private address and a public one
  outside the documentation ranges are real. An authority is whole when, up to
  its first `/`, `?`, `#` or closing mark, it reads as
  `[user[:password]@]host[:port]`, a host being a name, a slot or an address in
  brackets and a port digits, `port` or a slot: whole, the reading stops there,
  and not whole, the server is the one behind the last @. A closing mark is the
  partner of one that opened the address, the quote of its string where the
  string ends there, a bracket right in front of the scheme or an HTML tag. A
  mark with no partner stops the reading only behind what is surely a whole
  server. Where it is not surely whole, both readings are taken: the server in
  front of the mark is not dropped for the text behind a later @. A name ends at
  the first character a server name cannot hold, in the authority, in `?host=`
  and behind a decoded `%3A`, and at a slot with no dot behind it: a slot inside
  a label, of any template's form, ends nothing. A line is read as written and as its codes spell it, a backslash escape, an HTML entity, percent-encoding once
  or twice or a terminal's colour code, so that a code hides no address and
  cuts none: in the line as written, a quote or a blank that a code would give
  ends nothing. A quote with the string going on behind it, joined to another,
  closes nothing. A name a slot gives for when it is not filled is what stands
  there: a dotted name in quotes behind a colon, a comma, `||`, `??`, `or`,
  `else` or `default`, without quotes only in `${NAME:name}`,
  `${env:N,name}`, `${env:N:name}` or `${env:N:-name}` and the same behind
  `oc.`, at the start of the slot and each item of a list there, and each name
  of a list a shell expands. What stands on each side of a tag is a server of its own. A slot
  joined to a port is part of the port, and a slot alone in a port's place is
  the port where its name says so: a password may start like a variable, and
  the word `port` behind a user is a password's.
- from: AG-283
- kind: defect-permitting
- status: active
- direction: refuse-only: what passes is AG-283.4's
REQ
shape_pin 'AG-283.2:refuse-only'
req AG-283.2

AG283_H=$AG283_HOST
ag283_case 1 'postgres' "postgres://u:p@$AG283_H/d" "$AG283_H"
ag283_case 1 'postgresql' "url = postgresql://$AG283_H:5432/d" "$AG283_H"
ag283_case 1 'postgresql with a driver' "postgresql+asyncpg://u:p@$AG283_H/d"
ag283_case 1 'mysql' "mysql://u@$AG283_H/d"
ag283_case 1 'mysql with a driver' "mysql+pymysql://u:p@$AG283_H/d"
ag283_case 1 'mariadb' "mariadb://u@$AG283_H/d"
ag283_case 1 'mariadb with a driver' "mariadb+mariadbconnector://u@$AG283_H/d"
ag283_case 1 'mongodb' "mongodb://u:p@$AG283_H:27017/d"
ag283_case 1 'mongodb+srv' "mongodb+srv://u:p@$AG283_H/d"
ag283_case 1 'redis' "redis://$AG283_H:6379/0"
ag283_case 1 'redis with a driver' "redis+sentinel://$AG283_H"
ag283_case 1 'rediss' "rediss://:pw@$AG283_H:6380"
ag283_case 1 'amqp' "amqp://u:p@$AG283_H:5672//"
ag283_case 1 'amqps' "amqps://u:p@$AG283_H/v"
ag283_case 1 'amqp with a driver' "amqp+ssl://u:p@$AG283_H/v"
ag283_case 1 'a jdbc: prefix' "jdbc:postgresql://$AG283_H/d"
ag283_case 1 'a Connector/J replication form' "jdbc:mysql:replication://$AG283_H,localhost/d"
ag283_case 1 'a prefix joined with +' "db+postgresql://u@$AG283_H/d"
ag283_case 1 'capital letters' "POSTGRESQL://u@${AG283_H^^}/d"
ag283_case 1 'the second server of a list' "mongodb://u:p@localhost:27017,$AG283_H:27017/d" "$AG283_H"
ag283_case 1 'the second address of a list' "redis://localhost:1,redis://$AG283_H:2" "$AG283_H"
ag283_case 1 'a server given as ?host=' "postgresql:///d?host=$AG283_H" "$AG283_H"
ag283_case 1 'the second of two in &host=' "postgresql://u@/d?port=5432&host=localhost,$AG283_H" "$AG283_H"
ag283_case 1 'a server without the address around: none' "postgresql://u@localhost/d?host=$AG283_H:5432"
ag283_case 1 'a private address' "redis://10${o}0${o}0${o}5:6379"
ag283_case 1 'another private address' "postgres://u:p@192${o}168${o}1${o}20/d"
ag283_case 1 'a public address' "mysql://u@45${o}33${o}12${o}9/d"
c=:
ag283_case 1 'a private IPv6 address' "redis://[fd00$c${c}5]:6379"
ag283_case 1 'a public IPv6 address' "redis://[2a01${c}4f8$c${c}1]:6379"
ag283_case 1 'a placeholder for user and password' "postgresql://<user>:<password>@$AG283_H/d" "$AG283_H"
ag283_case 1 'a placeholder password with spaces' "postgresql://u:<your password>@$AG283_H/d" "$AG283_H"
ag283_case 1 'a password that holds a quote' "redis://u:pa\"ss@$AG283_H/0" "$AG283_H"
ag283_case 1 'a password that holds a bracket' "redis://u:pa)ss@$AG283_H/0" "$AG283_H"
ag283_case 1 'a password that holds a #' "postgres://u:pa#ss@$AG283_H/d" "$AG283_H"
ag283_case 1 'a password that holds a slash' "postgres://u:pa/ss@$AG283_H/d" "$AG283_H"
ag283_case 1 'a password read from the environment' "f\"postgresql://u:{os.environ['PW']}@$AG283_H/d\"" "$AG283_H"
ag283_case 1 'a default for the server' "postgres://u@\${DB_HOST:-$AG283_H}:5432/d" "$AG283_H"
ag283_case 1 'escaped slashes' "{\"url\": \"redis:\\/\\/$AG283_H\"}" "$AG283_H"
ag283_case 1 'minified JSON with an address in it' "{\"u\":\"redis://$AG283_H\",\"m\":\"a@example.com\"}" "$AG283_H"
ag283_case 1 'a server followed by a placeholder path' "redis://$AG283_H/{db}" "$AG283_H"
ag283_case 1 'bold in markdown' "**redis://$AG283_H**" "$AG283_H"
ag283_case 1 'a placeholder for the port alone' "redis://$AG283_H:{port}/0" "$AG283_H"
ag283_case 1 'a placeholder elsewhere on the line' "redis://<user>@localhost <x> redis://$AG283_H" "$AG283_H"
ag283_case 1 'a server a bracket closes behind' "[see redis://$AG283_H] and {url: redis://$AG283_H}"
ag283_case 1 'a server a slot follows at once' "f\"redis://$AG283_H{suffix}\""
ag283_case 1 'a slot that does not stand for the server' "redis://db$o\$REGION$o$AG283_IO"
ag283_batch rule1 'every address of rule 1'

# --- what passes ------------------------------------------------------------

requirement AG-283.4 <<'REQ'
- text: These pass: names under `.invalid`, `.example`, `.test` and
  `.localhost`, and `example.com`, `.net` and `.org` with what is under them;
  `localhost`, loopback addresses, the documentation ranges and their IPv6
  sibling, and `host.docker.internal`; a server name without a dot; a
  placeholder, `...`, `<server>`, `$DB_HOST`, `{host}`, a run of x's or a
  name that opens with `your-`, in the place of the server, the instance or
  the project; an address with no server in it; a provider's website, console
  and documentation; a bare 20-letter word and a bare UUID. A placeholder
  elsewhere, in the region, the user or the password, excuses nothing. A Neon
  endpoint alone needs a digit in its last part, and a Supabase pooler alone
  has nothing joined to it. An @ behind a whole server, such as `localhost`, a
  dotted name or a name with a database's port, is the text's and no password's,
  and what a pattern allows any server by is a placeholder. A dotted word a
  slot holds behind none of the separators of a default, `{settings.db.host}`,
  a call given as one and the source a reference is read from, `${self:a.b}`,
  are no names. Everything in braces that is no tag, object or counter is a
  slot, whatever expression it holds, and so is a slot inside one of those. A
  reserved name, or
  a provider's own host, is one whatever is written behind it, or in front of it
  as the letter of an escape.
- from: AG-283
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-283.4'
req AG-283.4

ag283_case - 'under .invalid' "postgres://u:p@db${o}prod${o}example${o}invalid/d"
ag283_case - 'under .example' 'redis://cache.corp.example:6379'
ag283_case - 'under .test' 'mysql://u@db.corp.test/d'
ag283_case - 'under .localhost' 'redis://cache.localhost'
ag283_case - 'example.com' 'amqp://u:p@example.com/v'
ag283_case - 'under example.org and example.net' 'redis://a.example.org redis://b.example.net'
ag283_case - 'localhost, in any case' 'redis://LocalHost:6379'
ag283_case - 'loopback addresses' 'redis://127.0.0.1 redis://127.8.9.1:1 redis://127.1 redis://[::1]:6379'
ag283_case - 'the documentation ranges' 'redis://192.0.2.1 redis://198.51.100.7 redis://203.0.113.9:6379'
ag283_case - 'the IPv6 documentation ranges' 'redis://[2001:db8::1]:6379 redis://[3fff::2]'
ag283_case - 'host.docker.internal' 'postgres://u@host.docker.internal:5432/d'
ag283_case - 'a server name without a dot' 'postgres://u:p@db:5432/d redis://host:port amqp://rabbitmq'
ag283_case - '... as the server' 'postgresql://user:password@.../db and redis://...'
ag283_case - 'angle brackets' 'postgres://u@<server>:5432/d postgres://<user>:<pw>@<host>.<domain>/d'
ag283_case - 'a shell variable' 'redis://$DB_HOST:6379 postgres://u@${DB_HOST}/d'
ag283_case - 'a variable and a domain of nothing but generic words' 'redis://$HOST.internal.cloud'
ag283_case - 'braces' 'f"redis://{host}:{port}" mysql://{{ db_host }}/d'
ag283_case - 'a dotted slot of Python' 'f"postgresql://{u}:{p}@{settings.db.host}:5432/x"'
ag283_case - 'a call in a slot' 'f"redis://{os.environ.get('"'"'REDIS'"'"')}/0"'
ag283_case - 'a slot of a Helm chart' 'url: redis://{{.Values.redis.host}}:6379'
ag283_case - 'a format slot' '"postgres://%s:%s@%s/d" % (u, p, host)'
ag283_case - 'x for the server' 'mongodb+srv://u@cluster0.xxxxx.mongodb.net/d'
ag283_case - 'a bracketed placeholder' 'redis://[HOST]:6379'
ag283_case - 'the scheme as a prefix in code' 'if url.startswith("postgresql://"): pass'
ag283_case - 'a socket path as ?host=' 'postgresql:///d?host=/var/run/postgresql'
ag283_case - 'a placeholder project of Neon' "<endpoint>$o$AG283_R${o}aws${o}neon${o}tech"
ag283_case - 'a placeholder project of Supabase' 'db.<ref>.supabase.co and [PROJECT-REF].supabase.co'
ag283_case - 'your- in the place of the project' 'https://your-project.supabase.co'
ag283_case - 'a placeholder pooler region' 'aws-0-<region>.pooler.supabase.com'
ag283_case - 'a placeholder Azure server' '<server>.postgres.database.azure.com {name}.redis.cache.windows.net'
ag283_case - 'a wildcard' '*.us-east-1.rds.amazonaws.com *.neon.tech'
ag283_case - 'a domain alone' '".neon.tech", ".rds.amazonaws.com", ".supabase.co", "mongodb.net"'
ag283_case - 'provider websites and documentation' \
  'https://neon.tech/docs console.neon.tech pg.neon.tech https://supabase.com/docs www.upstash.io'
ag283_case - 'AWS documentation and service hosts' \
  'https://docs.aws.amazon.com/rds.html rds.amazonaws.com monitoring.rds.amazonaws.com rds.us-east-1.amazonaws.com'
ag283_case - 'the RDS certificate bundle' \
  'https://truststore.pki.rds.amazonaws.com/global.pem truststore.pki.us-gov-west-1.rds.amazonaws.com'
ag283_case - 'the Redshift host every account shares' \
  "express-default${o}express$o$AG283_R${o}redshift-serverless${o}amazonaws${o}com"
ag283_case - "Azure's private DNS zones" \
  'privatelink.postgres.database.azure.com privatelink.database.windows.net privatelink.redis.cache.windows.net'
ag283_case - 'hosts of other providers that are no database' \
  'qstash.upstash.io qstash-us-east-1.upstash.io customer.cloudamqp.com myapp.up.railway.app x.onrender.com'
ag283_case - "Qdrant's website, documentation and API" \
  'https://qdrant.tech/documentation/cloud/cluster-access/ https://cloud.qdrant.io/ api.cloud.qdrant.io'
ag283_case - 'a provider as an address host' 'redis://console.neon.tech'
ag283_case - 'a bare UUID' "cluster_id = $AG283_UUID"
ag283_case - 'a bare word of 20 lowercase letters' 'internationalization and qzjwkvmprojmadeupxyz'
ag283_case - 'a CSS class that opens with red-' '.red-internationalization { }'
ag283_case - 'a reserved name whose first part has a fixed shape' "$AG283_RENDER_ID${o}example${o}invalid"
ag283_case - 'a longer name that only holds a domain' "x${o}neon${o}tech${o}example${o}com"
ag283_case - 'a version and a module' 'version 10.0.0.5, python -m http.server, import redis.asyncio'
ag283_case - 'another scheme' "https://$AG283_HOST/ git://$AG283_HOST"
ag283_batch passing 'nothing'

# A placeholder elsewhere excuses nothing.
req AG-283.4
ag283_case 2 'a placeholder region does not excuse the instance' \
  "$AG283_M${o}c1a2b3${o}<region>${o}rds${o}amazonaws${o}com"
ag283_case 2 'a Neon endpoint under a placeholder region' "$AG283_NEON_ID${o}<region>${o}aws${o}neon${o}tech"
ag283_case 2 'a placeholder password does not excuse the server' "password=<password> host=$AG283_NEON"
ag283_case 1 'a placeholder password does not excuse an address' "redis://u:<password>@$AG283_HOST" "$AG283_HOST"
ag283_batch excuses 'a placeholder elsewhere'

# --- rule 2: a hosted database, no address around it -------------------------

requirement AG-283.3 <<'REQ'
- text: The server name of a hosted database fails with no address around it,
  in a comment or a document: a name with a project, region or instance part
  under the database domain of Neon, Supabase, Amazon RDS, Redshift or
  ElastiCache, Azure's databases and caches, MongoDB Atlas, CockroachDB,
  PlanetScale, Render, Railway, Upstash, Redis Cloud, Aiven, DigitalOcean,
  Timescale, CloudAMQP or Qdrant Cloud. The first part alone fails where the
  provider gives it a fixed shape: a Neon endpoint, a Render instance and a
  Supabase pooler. A Supabase project id fails after `postgres.`. Behind a
  name, anything but a letter or a digit ends it, so a file's ending, a date or
  a word hides nothing, and a code in front of it hides nothing either. A form
  that looks like a placeholder and holds what a rule would find is no
  placeholder, and a tag or a label in front of a name is none. Nor is what is
  a tag of a template, `{% %}`, `{# #}` or a `{{ }}` that opens with a keyword,
  `#`, `/`, `^`, `!`, `>` or `/*`, a JSON object or a dict by its quoted key,
  or a pattern's counter, `{n,m}`, `{n,}` or `{n}` behind a `]` or a `)`, where
  no more of a label follows it. `{0}` alone is a slot. A `*.` or a
  pattern's quantifier in front of a name adds no label, and names nobody only
  in front of what is nobody's: a region, a cell, a letter or a word of the
  service. A backslash
  and a letter are not decoded: a name behind them is read with the letter and
  without it.
- from: AG-283
- kind: defect-permitting
- status: active
- direction: refuse-only: what passes is AG-283.4's
REQ
shape_pin 'AG-283.3:refuse-only'
req AG-283.3

ag283_hosted() {  # ag283_hosted <label> <name> -- alone in a comment, rule 2
  ag283_case 2 "$1" "# see $2 for this" "$2"
}
AG283_AZ=database${o}azure${o}com
ag283_hosted 'Neon' "$AG283_NEON"
ag283_hosted 'Neon, its pooler' "$AG283_NEON_ID${h}pooler${o}c-2$o$AG283_R${o}aws${o}neon${o}tech"
ag283_hosted 'Supabase, the database' "db$o$AG283_REF${o}supabase${o}co"
ag283_hosted 'Supabase, the project API' "$AG283_REF${o}supabase${o}co"
ag283_hosted 'Supabase, the pooler' "$AG283_POOLER${o}pooler${o}supabase${o}com"
ag283_hosted 'RDS, an instance' "$AG283_RDS"
ag283_hosted 'RDS, a cluster' "$AG283_M${o}cluster-c1a2b3$o$AG283_R${o}rds${o}amazonaws${o}com"
ag283_hosted 'RDS, a proxy' "$AG283_M${o}proxy-c1a2b3$o$AG283_R${o}rds${o}amazonaws${o}com"
ag283_hosted 'RDS in China' "$AG283_M${o}c1a2b3${o}rds$o$AG283_R${o}amazonaws${o}com${o}cn"
ag283_hosted 'Redshift' "$AG283_M${o}c1a2b3$o$AG283_R${o}redshift${o}amazonaws${o}com"
ag283_hosted 'Redshift serverless' "$AG283_M${o}123456789012$o$AG283_R${o}redshift-serverless${o}amazonaws${o}com"
ag283_hosted 'Redshift in China' "$AG283_M${o}c1a2b3${o}redshift$o$AG283_R${o}amazonaws${o}com${o}cn"
ag283_hosted 'ElastiCache, a node' "$AG283_M${o}abc123${o}0001${o}zzn9${o}cache${o}amazonaws${o}com"
ag283_hosted 'ElastiCache, serverless' "$AG283_M${h}abc123${o}serverless${o}zzn9${o}cache${o}amazonaws${o}com"
ag283_hosted 'Azure PostgreSQL' "$AG283_M${o}postgres${o}$AG283_AZ"
ag283_hosted 'Azure MySQL' "$AG283_M${o}mysql${o}$AG283_AZ"
ag283_hosted 'Azure MariaDB' "$AG283_M${o}mariadb${o}$AG283_AZ"
ag283_hosted 'Azure SQL' "$AG283_M${o}database${o}windows${o}net"
ag283_hosted 'Azure SQL in the government cloud' "$AG283_M${o}database${o}usgovcloudapi${o}net"
ag283_hosted 'Cosmos DB' "$AG283_M${o}documents${o}azure${o}com"
ag283_hosted 'Cosmos DB for MongoDB' "$AG283_M${o}mongo${o}cosmos${o}azure${o}com"
ag283_hosted 'DocumentDB on Azure' "$AG283_M${o}mongocluster${o}cosmos${o}azure${o}com"
ag283_hosted 'Cosmos DB for PostgreSQL' "c-$AG283_M${o}abc123def456gh${o}postgres${o}cosmos${o}azure${o}com"
ag283_hosted 'Azure Cache for Redis' "$AG283_M${o}redis${o}cache${o}windows${o}net"
ag283_hosted 'Azure Managed Redis' "$AG283_M$o$AG283_R${o}redis${o}azure${o}net"
ag283_hosted 'Azure Redis Enterprise' "$AG283_M$o$AG283_R${o}redisenterprise${o}cache${o}azure${o}net"
ag283_hosted 'an Azure server with a generic name' "sql${o}postgres${o}$AG283_AZ"
ag283_hosted 'MongoDB Atlas' "cluster0${o}ab1cd${o}mongodb${o}net"
ag283_hosted 'MongoDB Atlas, the older form' "$AG283_M${h}shard-00-00-ab1cd${o}mongodb${o}net"
ag283_hosted 'CockroachDB' "$AG283_M${h}147${o}6wr${o}cockroachlabs${o}cloud"
ag283_hosted 'PlanetScale' "aws${o}connect${o}psdb${o}cloud"
ag283_hosted 'PlanetScale Postgres' "$AG283_M${o}pg${o}psdb${o}cloud"
ag283_hosted 'Render Postgres' "$AG283_RENDER_ID${o}oregon${h}postgres${o}render${o}com"
ag283_hosted 'Render, any instance name' "$AG283_M${o}oregon${h}redis${o}render${o}com"
ag283_hosted 'Railway' "shuttle${o}proxy${o}rlwy${o}net"
ag283_hosted 'Railway, the older form' "containers-us-west-42${o}railway${o}app"
ag283_hosted 'Upstash' "us1-merry-cat-32748${o}upstash${o}io"
ag283_hosted 'Upstash Vector' "$AG283_M${h}vector${o}upstash${o}io"
ag283_hosted 'Redis Cloud' "$AG283_M${h}cat-12345${o}db${o}redis${o}io"
ag283_hosted 'Redis Cloud, redns' "redis-12345${o}c99$o$AG283_R${o}ec2${o}redns${o}redis-cloud${o}com"
ag283_hosted 'Redis Cloud, rlrcp' "redis-12345${o}c99${o}zz-1${o}ec2${o}cloud${o}rlrcp${o}com"
ag283_hosted 'Redis Cloud, redislabs' "redis-12345${o}c99${o}zz-1${o}ec2${o}cloud${o}redislabs${o}com"
ag283_hosted 'Aiven' "$AG283_M${h}proj${o}a${o}aivencloud${o}com"
ag283_hosted 'DigitalOcean' "$AG283_M${h}do-user-19081923-0${o}db${o}ondigitalocean${o}com"
ag283_hosted 'Timescale' "abc123defg${o}hij456klmn${o}tsdb${o}cloud${o}timescale${o}com"
ag283_hosted 'Tiger Cloud' "abc123defg${o}hij456klmn${o}tsdb${o}cloud${o}tigerdata${o}com"
ag283_hosted 'CloudAMQP' "$AG283_M${h}cat${o}rmq2${o}cloudamqp${o}com"
ag283_hosted 'CloudAMQP, LavinMQ' "$AG283_M${h}cat${o}lmq${o}cloudamqp${o}com"
ag283_hosted 'CloudAMQP, the internal name' "$AG283_M${h}cat${o}in${o}cloudamqp${o}com"
ag283_hosted 'Qdrant Cloud' "$AG283_UUID$o$AG283_R${o}aws${o}cloud${o}qdrant${o}io"
ag283_hosted 'Qdrant Cloud, the cluster id under the domain' "$AG283_UUID${o}cloud${o}qdrant${o}io"
ag283_case 2 'Qdrant Cloud inside an https:// address' \
  "url = \"https://$AG283_UUID$o$AG283_R${o}aws${o}cloud${o}qdrant${o}io:6333\""
ag283_case 2 'capital letters' "# ${AG283_NEON^^}"
ag283_case 2 'the end of a sentence' "It is $AG283_NEON."
ag283_case 2 'a file name with the server in it' "certs/$AG283_RDS${o}pem"
ag283_case 2 'two endings behind it' "$AG283_RDS${o}sql${o}gz"
ag283_case 2 'a Neon endpoint alone' "# the $AG283_NEON_ID branch" "$AG283_NEON_ID"
ag283_case 2 'an older Neon endpoint alone' "ep${h}quiet${h}made${h}123456"
ag283_case 2 'a Render instance alone' "DB_HOST=$AG283_RENDER_ID" "$AG283_RENDER_ID"
ag283_case 2 'a Render Key Value instance alone' "red${h}cmadeup0123456789abc:6379"
ag283_case 2 'a Supabase pooler alone' "# moved to $AG283_POOLER" "$AG283_POOLER"
ag283_case 2 'a project id after postgres.' "user: postgres$o$AG283_REF" "$AG283_REF"
ag283_case 2 'and in capitals' "PGUSER=POSTGRES$o$AG283_REF"
ag283_case 2 'a slot straight behind the name' "f\"https://$AG283_REF${o}supabase${o}co{path}\"" "$AG283_REF"
ag283_case 2 'a variable straight behind the name' "https://$AG283_NEON\$SUFFIX" "$AG283_NEON"
ag283_batch hosted 'every name of rule 2'

ag283_case 2 'the first part is named as one' "# $AG283_NEON_ID"
ag283_batch part 'a bare first part'
holds 'the rule says it is the first part' "$AG283_OUT" \
  "rule 2: the first part of a hosted database's server name"

# --- what the two rules get to see -------------------------------------------
# Each case here was missed by the first version, and measured (review of PR
# #293): a slot that swallowed the name, a name whose edge was a code and no
# character, an address cut before its server.

req AG-283.2 AG-283.3
AG283_N=$AG283_RDS
AG283_E=$AG283_NEON_ID
AG283_A=redis://$AG283_HOST:6379
q='\'
# Something that is not a slot is not read as one.
ag283_case 2 'a name between tags' "<host>$AG283_N</host>" "$AG283_N"
ag283_case 2 'a name in a table cell' "<td>$AG283_N</td>"
ag283_case 2 'a name behind a break tag' "a<br>$AG283_N"
ag283_case 2 'a name behind a list tag' "<li>$AG283_N"
ag283_case 2 'a name behind a bracketed label' "[x]$AG283_N"
ag283_case 2 'a name in a command substitution' "\$(dig +short $AG283_N)"
ag283_case 2 'a name handed to a program' "\$(psql -h $AG283_N -c x)"
ag283_case 2 'a name as an Actions default' "\${{ inputs.host || '$AG283_N' }}"
ag283_case 1 'an address as an Actions default' "\${{ env.U || '$AG283_A' }}"
ag283_case 2 'a name in double braces' "{{ $AG283_N }}"
ag283_case 2 'a name behind a byte a slot could be' $'\x01'"$AG283_N"
# A name behind a code, or in front of one, is a name.
ag283_case 1 'behind a JSON newline' "\"a${q}n$AG283_A\""
ag283_case 2 'a first part behind a JSON newline' "\"a${q}n$AG283_E\""
ag283_case 2 'a project id behind a JSON newline' "\"a${q}npostgres$o$AG283_REF\""
ag283_case 1 'behind a JSON return' "\"a${q}r$AG283_A\""
ag283_case 2 'behind a coded newline' "\"a${q}u000a$AG283_E\""
ag283_case 2 'behind a percent-encoded newline' "a%0A$AG283_E"
ag283_case 1 'an address behind a colour code' $'\e[32m'"$AG283_A"
ag283_case 2 'a first part behind a colour code' $'\e[32m'"$AG283_E"
ag283_case 1 'behind a written colour code' "${q}x1b[32m$AG283_A"
ag283_case 2 'behind a colour code written in octal' "${q}033[1;32m$AG283_E"
ag283_case 2 'behind a newline encoded twice over' "\"a${q}${q}n$AG283_E\""
ag283_case 1 'an address encoded twice over' "?r=redis%253A%252F%252F$AG283_HOST"
ag283_case 2 'a name escaped as a pattern writes it' "ALLOWED = r'${AG283_N//./$q.}'"
ag283_case 1 'an address escaped as a pattern writes it' "r'redis:$q/$q/db$q.$AG283_IO'"
ag283_case 2 'a date behind a name' "$AG283_N-2026-01-01${o}sql"
ag283_case 2 'a word joined by _ behind it' "${AG283_N}_backup${o}sql"
for AG283_END in bak dump cer old local Then; do
  ag283_case 2 "a .$AG283_END behind a name" "see $AG283_N$o$AG283_END go"
done
ag283_case 2 'a name at the front of a very long run' "$AG283_N$(printf '.x%.0s' {1..400})"
ag283_case 2 'a first part with a word behind it' "$AG283_E-old"
ag283_case 2 'and joined by _' "${AG283_E}_old"
ag283_case 2 'a first part with a word in front' "dump-$AG283_E"
ag283_case 2 'a Render instance behind _' "dump_$AG283_RENDER_ID"
ag283_case 2 'a project id in a file name' "postgres$o$AG283_REF-backup${o}sql"
ag283_case 2 'and behind _' "dump_postgres$o$AG283_REF"
# An address is not cut before its server is read.
ag283_case 1 'a password with a letter whose second byte is 0xA0' "redis://u:p"$'\xc3\xa0'"ss@$AG283_HOST/0"
ag283_case 1 'a password of a digit, then &' "redis://u:9&Kx2@$AG283_HOST"
ag283_case 1 'of digits, then a bracket' "redis://u:12)3@$AG283_HOST"
ag283_case 1 'of digits, then a quote' "redis://u:12'3@$AG283_HOST"
ag283_case 1 'a password of symbols in a row' "redis://u:k)}9;q&@$AG283_HOST"
ag283_case 1 'a password with a quote and a symbol' "redis://u:a'&9@$AG283_HOST"
ag283_case 1 'a user name with a quote and no password' "redis://na\"me@$AG283_HOST"
ag283_case 1 'a very long password' "redis://u:$(printf 'x%.0s' {1..5000})@$AG283_HOST"
ag283_case 1 'an & of a query written as a code' "\"postgres:///d?a=1${q}u0026host=$AG283_HOST\""
ag283_case 1 'slashes written as codes' "\"redis:${q}u002F${q}u002F$AG283_HOST\""
ag283_case 1 'an @ written as a code' "\"redis://u:p${q}u0040$AG283_HOST\""
ag283_case 1 'an @ written as an HTML entity' "redis://u:p&#64;$AG283_HOST"
ag283_case 1 'a server in angle brackets' "redis://<$AG283_HOST>:6379"
ag283_case 1 'a password that holds a subscript of code' "f\"postgresql://u:{os.environ['PW']}@$AG283_HOST/d\""
ag283_case 1 'a password with the quote, escaped in its string' "\"redis://u:pa${q}\",ss@$AG283_HOST\""
ag283_case 1 'a server a brace follows' "{url: redis://$AG283_HOST}"
ag283_case 1 'a server as (host=) of an address' "jdbc:mysql://address=(host=$AG283_HOST)(port=3306)/d"
ag283_batch seen 'what the rules get to see'

# DECODING CUTS NOTHING (review round 2 of PR #293): the address rule reads the
# line as written and as its codes spell it, so a quote or a blank a code
# decodes to ends no password.
req AG-283.2
AG283_P=$AG283_HOST
for AG283_CODE in %22 %27 '&quot;' "${q}u0022"; do
  ag283_case 1 "a quote written as $AG283_CODE in a quoted password" "\"redis://u:pa${AG283_CODE}ss@$AG283_P\""
done
ag283_case 1 'a password with a written tab, as an .env file holds it' "redis://u:pa${q}tss@$AG283_P"
ag283_case 1 'and a written newline' "redis://u:pa${q}nss@$AG283_P"
ag283_case 1 'a password with a bracketed part' "redis://u:aa[bc]dd@$AG283_P"
ag283_case 1 'and a part in angle brackets' "redis://u:a<b>x@$AG283_P"
ag283_case 1 'a ? and a = written as codes in a password' "redis://u:12%3Fa%3Db@$AG283_P"
ag283_case 1 'and in a user name' "redis://tok%3Fa%3Db@$AG283_P"
# Strings joined together: a quote with the string going on behind it.
ag283_case 1 'a password joined by +' "\"redis://u:\"+pw+\"@$AG283_P\""
ag283_case 1 'a shell string joined to another' "'redis://u:'\"\$PW\"'@$AG283_P/0'"
ag283_case 1 'a variable between two quotes' "\"redis://u:\"\$PW\"@$AG283_P\""
ag283_case 1 'a quoted default inside a string' "\"redis://u:\${PW:-\"x\"}@$AG283_P\""
ag283_case 1 'a password joined by . as PHP writes it' "'redis://u:'.\$pw.'@$AG283_P'"
# A password that holds an @, or what closes a tag.
ag283_case 1 'a password that holds an @ and then a quote' "redis://u:pa@\"ss@$AG283_P"
ag283_case 1 'and an @ and then a bracket' "redis://u:12@)3@$AG283_P"
ag283_case 1 'a password that holds </' "redis://u:pa</ss@$AG283_P"
ag283_case 1 'a password that holds <!' "redis://u:pa<!ss@$AG283_P"
ag283_case 1 'an apostrophe of a word opens no string' "it's redis://u:pa')ss@$AG283_P"
ag283_case 1 'an interface behind an IPv6 address' "redis://[fe80$c${c}1%\$IFACE]:6379"
ag283_batch cut 'a password of any characters'

req AG-283.3
# A backslash and a letter are not decoded: they may be a Windows path's.
ag283_case 2 'a first part in a Windows path' "C:${q}dumps${q}$AG283_NEON_ID.sql"
ag283_case 2 'and in one written in JSON' "\"C:${q}${q}dumps${q}${q}$AG283_NEON_ID.sql\""
ag283_case 2 'a Render instance in a Windows path' "C:${q}dumps${q}$AG283_RENDER_ID.sql"
ag283_batch windows 'a Windows path'

# A whole server, then a separator and an address: the @ is the text's.
req AG-283.4
ag283_m=a@$AG283_IO
ag283_case - 'the environment as docker inspect prints it' "{\"Env\":[\"REDIS_URL=redis://localhost:6379\",\"R=git@github${o}com:a/b\"]}"
ag283_case - 'a server:port in brackets' "(redis://localhost:6379),$ag283_m"
ag283_case - 'a Markdown link' "[x](redis://localhost),$ag283_m"
ag283_case - 'a server:port and a |' "redis://localhost:6379|$ag283_m"
ag283_case - 'a server:port and a ;' "redis://localhost:6379;$ag283_m"
ag283_case - 'a server list and a |' "redis://localhost:1,localhost:2|$ag283_m"
ag283_case - 'a plain name with a database port' "[\"DB=redis://cache:6379\",\"MAIL=$ag283_m\"]"
ag283_case - 'a plain name alone and a bracket' "redis://cache),$ag283_m"
ag283_case - 'a plain name and a JSON comma' "redis://cache,\"$ag283_m\""
ag283_case - 'a quoted string that ends behind a plain name' "{\"u\":\"redis://cache\",\"m\":\"$ag283_m\"}"
ag283_case - 'an end tag behind a plain name' "<b>redis://u:pw@cache</b>,$ag283_m"
ag283_case - 'a server:port a square bracket closes' "[redis://localhost:6379]|$ag283_m"
ag283_case - 'a plain name with a database port, unquoted' "redis://cache:6379|$ag283_m"
ag283_case - 'a project id as a variable in a command' "X=\$(curl -s https://\$REF${o}supabase${o}co/rest)"
ag283_case - 'and as a format slot in one' "\$(printf \"https://%s${o}supabase${o}co\" \"\$REF\")"
AG283_NT=us${h}fake${h}9${o}aws${o}neon${o}tech
ag283_case - 'a pattern that allows any server, .*' "^.*${q}.${AG283_NT//./$q.}\$"
ag283_case - 'and by a class of characters' "[a-z0-9-]+${q}.${AG283_NT//./$q.}"
ag283_case - 'and by a group' "(.+)${q}.${AG283_NT//./$q.}"
ag283_case - 'a pattern of an address' "redis://.+${q}.${AG283_IO//./$q.}"
ag283_case - 'an @ in the query of a port no database has' "redis://h:1?a=1&u=x@$AG283_IO"
ag283_case - 'a reserved name written by codes' 'redis://quokka.acme%2Einvalid:6379'
ag283_batch joined 'the address behind a whole server'

# WHEN AN ADDRESS IS WHOLE, WHERE A NAME ENDS AND WHAT A PATTERN IN FRONT MAY
# TAKE (review round 3 of PR #293): three rules in the place of special cases.
req AG-283.2
ag283_case 1 'a slot for the user, a password with #' "postgres://\${DB_USER}:pa#ss@$AG283_P"
ag283_case 1 'a slot for the user, a password with a quote' "redis://{user}:pa\"ss@$AG283_P"
ag283_case 1 'a slot for the user, a password joined to it' "postgres://\$U:\"\$P\"@$AG283_P/d"
ag283_case 1 'a slot for user and password, and a quote' "postgres://%s:%s\"@$AG283_P"
ag283_case 1 'a user that holds a quote, with a password' "postgres://o'neil:pw@$AG283_P"
ag283_case 1 'a slot for the user, digits and a bracket' "redis://\${DB_USER}:12)3@$AG283_P"
ag283_case 1 'a dotted user, digits and a bracket' "redis://first${o}last:12)3@$AG283_P"
ag283_case 1 'digits and a comma before a #' "redis://u:12,#3@$AG283_P"
ag283_case 1 'a bracket of its own inside a bracketed address' "(redis://u:p(a),b@$AG283_P)"
ag283_case 1 'a server in round brackets' "redis://($AG283_P):6379"
ag283_case 1 'a private IPv6 server as ?host= at the end of a sentence' "postgresql:///d?host=fd00$c${c}5."
ag283_batch whole 'an address that is not whole'

req AG-283.4
ag283_case - 'an @ in the query behind user and server' "postgres://u:p@db/app?application_name=svc@$AG283_IO"
ag283_case - 'an address behind a path' "\"A=postgres://u:p@db/app${q}nMAIL=$ag283_m\""
ag283_case - 'a link to a server with a user' "[x](postgres://u:p@db/app),$ag283_m"
ag283_case - 'a list of servers with a query' "mongodb://u:p@mongo1,mongo2/db?x=$ag283_m"
ag283_case - 'brackets close an address' "(redis://u:pw@cache),$ag283_m"
ag283_case - 'angle brackets close one' "<redis://u:pw@cache>,$ag283_m"
ag283_case - 'braces close one' "{redis://u:pw@cache},$ag283_m"
ag283_case - 'a whole server with a user and a port, and a |' "redis://u:p@db:5432|$ag283_m"
ag283_case - 'a server:port, a comma and a quoted address' "redis://localhost:6379,\"$ag283_m\""
ag283_case - 'a wildcard inside a label' "redis://db-*$o$AG283_IO"
ag283_case - 'a host and a port not filled in, and a |' "redis://\${HOST}:\${PORT}|$ag283_m"
ag283_case - 'the words for them, and a |' "redis://host:port|$ag283_m"
# A reserved name is reserved whatever is written behind it.
AG283_EX=db${o}example${o}com
ag283_case - 'a reserved name, a tag behind it' "redis://$AG283_EX<br>Next"
ag283_case - 'a documentation address, a tag behind it' 'redis://192.0.2.1<br>Next'
ag283_case - 'a reserved name, a coded port behind it' "redis://$AG283_EX%3A5432"
ag283_case - 'a reserved name, a coded newline behind it' "redis://$AG283_EX%0Anext"
ag283_case - 'a reserved ?host=, a coded & behind it' "postgresql:///app?host=$AG283_EX${q}u0026port=1"
ag283_case - 'a reserved ?host=, a written newline behind it' "postgresql:///app?host=$AG283_EX${q}nX=1"
# Behind a letter of an escape, a provider's own host is the answer.
ag283_case - "a provider's API behind a written newline" "see${q}napi${o}supabase${o}co"
ag283_case - "a provider's website behind one" "see${q}nwww${o}mongodb${o}net"
ag283_case - "a provider's console behind one" "see${q}nconsole${o}upstash${o}io"
ag283_case - 'a pattern in front of a region alone' "NO_PROXY=*${o}eu${h}fake${h}1${o}aws${o}neon${o}tech"
ag283_batch ended 'a whole address, and a reserved name'

req AG-283.3
AG283_W=northwind${o}database${o}windows${o}net
ag283_case 2 'a wildcard in front of a server of Azure' "NO_PROXY=*.$AG283_W" "$AG283_W"
ag283_case 2 'a wildcard in front of an RDS name' "*.$AG283_RDS"
ag283_case 2 'a wildcard in front of an Atlas name' "*.northwind${o}mongodb${o}net"
ag283_case 2 'a first part behind \b' "${q}b$AG283_NEON_ID"
ag283_case 2 'a Render instance behind \b' "${q}b$AG283_RENDER_ID"
ag283_case 2 'a wildcard in front of a name that only opens like a cloud' "*.aws-northwind${o}mongodb${o}net"
ag283_batch wild 'a name a pattern stands in front of'

# WHERE IT IS NOT SURE WHERE THE AUTHORITY ENDS, BOTH READINGS ARE TAKEN
# (review round 4 of PR #293): a server is not dropped for the text behind a
# later @.
req AG-283.2
AG283_AT=git@localhost
ag283_case 1 'a slot for the port, then an @' "\"A=redis://$AG283_P:\$PORT${q}nR=$AG283_AT\""
ag283_case 1 'a port that is no database, then an @' "\"A=redis://$AG283_P:443${q}nR=$AG283_AT\""
ag283_case 1 'a user, a slot for the port and a ;' "redis://u:p@$AG283_P:\$PORT;$AG283_AT"
ag283_case 1 'an empty port and an @ in the query' "postgres://u:p@$AG283_P:/db?application_name=svc@localhost"
ag283_case 1 'a list ending in a comma and an @ in the query' "mongodb://u:p@$AG283_P:27017,/?x=me@localhost"
ag283_case 1 'a list comma behind a port, then an @' "\"A=redis://$AG283_P:6379,/d${q}nR=$AG283_AT\""
ag283_case 1 'a name with a letter outside ASCII, and an @ in the query' "redis://stra"$'\xc3\x9f'"e$o$AG283_IO/0?x=me@localhost"
ag283_case 1 'a password that holds ), in brackets' "(redis://u:a),b@$AG283_P)"
ag283_case 1 'and ], in square ones' "[redis://u:a],b@$AG283_P]"
ag283_case 1 'a slot inside a label, then an @' "\"redis://:p@db.\$ENV$o$AG283_IO${q}nR=$AG283_AT\""
# A SLOT INSIDE A LABEL ENDS NO NAME, however it is written.
for AG283_SLOT in '{settings.db.region}' '{region!r}' '${local.regions[0]}' "{{a['b']}}" "{os.environ['R']}" \
                  '%{r}' '#{r}' '[[r]]'; do
  ag283_case 1 "a label that is $AG283_SLOT" "redis://cache.$AG283_SLOT$o$AG283_IO:6379" "$AG283_IO"
done
ag283_case 1 'a password that holds ${ and an @ behind it' "{\"u\":\"redis://u:pa\${ss@$AG283_P\"}"
ag283_case 1 'a password that holds a } in JSON' "{\"u\":\"redis://u:pa}ss@$AG283_P\"}"
ag283_case 1 'a password that holds ), and an @ in the query' "redis://u:a),b@$AG283_P/0?x=me@localhost"
ag283_case 1 'a server a mark of no address follows' "redis://$AG283_P=1"
ag283_case 1 'a port that is no port, and no @' "redis://$AG283_P:http"
ag283_batch both 'a server in either reading'

req AG-283.4
ag283_M=me@corp${h}mail${h}made${h}up${o}io
ag283_case - 'a slot for the host, then somebody' "\"A=redis://\$HOST:6379${q}nM=$ag283_M\""
ag283_case - 'and a |' "redis://\$HOST:6379|$ag283_M"
ag283_case - 'a plain name and a slot for the port' "\"redis://db:\$PORT${q}nM=$ag283_M\""
ag283_case - 'a user and a slot for the host' "redis://u:p@\$HOST;M=$ag283_M"
AG283_SL='${N}'
ag283_case - 'a slot inside a label of a reserved name' "redis://prod.cache-$AG283_SL-ro.example.com:6379|$ag283_M"
ag283_case - 'half a user and password is no server' "redis://first${o}last:pa/ss@localhost"
ag283_case - 'a slot inside a label and one for the port' "redis://prod.cache-$AG283_SL-ro.example.com:\$PORT|$ag283_M"
ag283_case - 'a reserved name with a letter outside ASCII, a path and an @' "redis://u:p@stra"$'\xc3\x9f'"e.example.com/0?x=$ag283_M"
ag283_case - 'an empty item behind a list, a path and an @' "redis://u:p@localhost,/?x=$ag283_M"
for AG283_CELL in "c-2${o}us-east-2${o}aws${o}neon${o}tech" "gcp-us-central1${o}cockroachlabs${o}cloud" \
                  "j${o}db${o}ondigitalocean${o}com" "connect${o}psdb${o}cloud" "us-east${o}connect${o}psdb${o}cloud" \
                  "eu-central${o}aws${o}cloud${o}qdrant${o}io" "us-east4-0${o}gcp${o}cloud${o}qdrant${o}io" \
                  "serverless${o}use1${o}cache${o}amazonaws${o}com" \
                  "c99${o}us-east-1-1${o}ec2${o}redns${o}redis-cloud${o}com"; do
  ag283_case - "a wildcard for a shared cell, $AG283_CELL" "*.$AG283_CELL"
done
ag283_batch cells 'what is nobody'"'"'s'

# What is found in none of these is as much the rule's.
req AG-283.4
ag283_case - 'a documentation address at the end of a sentence' 'redis://192.0.2.1.'
ag283_case - 'a documentation address in bold' '**redis://192.0.2.1**'
ag283_case - 'a documentation address a brace closes' '{url: redis://198.51.100.7}'
ag283_case - 'a CSS class that opens with ep-' '.ep-button-group-disabled and ep-dark-mode-switcher'
ag283_case - 'a bare endpoint with no digit, a limit the README states' 'ep-quiet-made-abcdefgh'
ag283_case - "a pooler's first part with a word joined to it" "$AG283_POOLER-backup and x_$AG283_POOLER"
ag283_case - 'your- in an encoded link' '?r=https%3A%2F%2Fyour-project.supabase.co'
ag283_case - 'a later value of minified JSON' '"redis://${HOST}:${PORT}","r":"git@github.com:a/b"'
ag283_case - 'a ?host= of a later value' "\"redis://\${HOST}:\${PORT}\",\"r\":\"https://x${o}example${o}com/?host=$AG283_HOST\""
ag283_case - 'an HTML end tag closes an address' '<b>redis://localhost:6379</b>,a@gmail.com'
ag283_case - 'code that joins strings behind an address' '"redis://localhost"+"a@gmail.com"'
ag283_case - 'an address in a JSON string inside a JSON string' '{\"u\":\"redis://localhost:1\",\"m\":\"a@gmail.com\"}'
ag283_case - 'a line break closes an address' "\"redis://localhost:6379${q}nUSER=a@gmail${o}com\""
ag283_case - 'an @ in the query of server:port' 'postgresql://db:5432/app?user=svc@proj.example-iam'
ag283_batch unseen 'nothing'

# WHAT A SLOT GIVES AND WHAT IT HIDES (review round 5 of PR #293): a tag of a
# template is no slot, and a name a slot gives for when it is not filled is
# what stands there.
req AG-283.3
AG283_T=cluster0${o}ab12cde${o}mongodb${o}net
ag283_case 2 'a name behind a Helm if' "host: \"{{ if .Values.prod }}$AG283_W{{ else }}localhost{{ end }}\"" "$AG283_W"
ag283_case 2 'a name behind a Helm with that trims' "{{- with .x }}$AG283_W"
ag283_case 2 'a name behind a Helm end' "{{ end }}$AG283_RDS" "$AG283_RDS"
ag283_case 2 'a name behind a Jinja if' "{% if prod %}$AG283_T{% endif %}" "$AG283_T"
ag283_case 2 'a name behind a JSON object' "{\"level\":\"info\"}$AG283_RDS"
ag283_case 2 'a name behind the counter of a pattern' "[a-z0-9-]{1,20}${q}.$AG283_RDS"
ag283_batch tags 'a name behind a tag'

req AG-283.2
ag283_case 1 'a server behind a Helm if' "redis://{{ if .Values.prod }}$AG283_P{{ else }}localhost{{ end }}:6379" "$AG283_P"
ag283_case 1 'a default of Spring' "jdbc:postgresql://\${DB_HOST:$AG283_P}:\${DB_PORT:5432}/app" "$AG283_P"
ag283_case 1 'a default of JavaScript' "redis://\${process.env.H || '$AG283_P'}:6379"
ag283_case 1 'a default of JavaScript, ??' "redis://\${env.H ?? '$AG283_P'}:6379"
ag283_case 1 'a default of Python' "redis://{os.getenv('H', '$AG283_P')}"
ag283_case 1 'an or of Python' "redis://{h or '$AG283_P'}"
ag283_case 1 'an else of Python' "redis://{h if h else '$AG283_P'}"
ag283_case 1 'a default in backticks' "redis://\${env.H || \`$AG283_P\`}:6379"
ag283_case 1 'a default of Jinja' "redis://{{ h | default('$AG283_P') }}"
ag283_case 1 'a default of Helm' "redis://{{ .Values.h | default \"$AG283_P\" }}"
ag283_case 1 'a default of a variable of the serverless framework' "redis://\${env:H,$AG283_P}"
ag283_case 1 'a long default' "redis://\${process.env.THE_HOST_OF_THE_CACHE_THAT_THE_SERVICE_READS_AT_START_AND_ON_EVERY_RELOAD || '$AG283_P'}:6379"
ag283_case 1 'a list that a shell expands' "redis://{$AG283_P,two${o}$AG283_IO}:6379"
ag283_case 1 'a default with no colon' "redis://\${H-$AG283_P}:6379"
ag283_case 1 'a default that is an IPv6 address' "redis://\${H:-[2a01${c}4f8$c${c}1]}:6379"
ag283_case 1 'a password that starts like a port, and a quote' "redis://app:\$PASSPORT\"x@$AG283_P"
ag283_case 1 'a password that starts like a variable' "redis://app:\$ummer&2024@$AG283_P"
ag283_case 1 'and one with a ; behind it' "redis://app:\$ecret;x@$AG283_P"
ag283_case 1 'a slot joined to a port, then an @' "\"A=redis://$AG283_P:6379\${DB}${q}nR=$AG283_AT\""
ag283_case 1 'two slots for a port, then an @' "\"A=redis://$AG283_P:\$PORT\$PATH${q}nR=$AG283_AT\""
ag283_case 1 'a slot joined to a port no database has, then an @' "\"A=redis://$AG283_P:443\${DB}${q}nR=$AG283_AT\""
ag283_batch given 'what a slot gives'

req AG-283.4
ag283_case - 'a dotted word in a slot with no separator' 'redis://{settings.db.host}:5432 and ${spring.redis.host}'
ag283_case - 'a key of a map in a slot' "redis://{cfg['db.host']}:6379"
ag283_case - 'a call as the fallback' "redis://\${process.env.H || config.db.get()}:6379"
ag283_case - 'a call as a default with no quotes' "redis://\${H:config.db.get()}:6379"
ag283_case - 'a slot for the port, then a path and an @' "redis://db:\$PORT/0?x=$ag283_M"
ag283_case - 'where a reference is read from' 'redis://${self:custom.db.host}:6379'
ag283_case - 'a colon outside ${ } is no default' 'redis://{host:settings.width}:6379'
ag283_case - 'a name in a slot that is no tag' 'redis://cache.p-{{endpoint}}-ro.example.com/0'
ag283_case - 'a default that is reserved' "redis://\${DB_HOST:localhost}:\${DB_PORT:6379} {h or 'db.example.com'}"
ag283_case - 'a slot for the port by its name, then a mail address' "redis://cache:\${REDIS_PORT}|$ag283_M"
ag283_case - 'a slot joined to a port, then a mail address' "redis://cache:6379\${DB}|$ag283_M"
ag283_case - 'a slot joined to a port behind a slot for the host' "redis://\$HOST:6379\${DB}|$ag283_M"
ag283_batch gives 'what a slot does not give'

# WHAT IN BRACES IS A TAG IS A SHORT LIST, AND EVERYTHING ELSE IS A SLOT
# (review round 6 of PR #293): an expression can be written in more ways than a
# pattern knows.
req AG-283.3
ag283_case 2 'a name behind a Jinja comment' "{# prod #}$AG283_W" "$AG283_W"
ag283_case 2 'a name behind a section of Handlebars' "{{#if x}}$AG283_W"
ag283_case 2 'a name behind the end of one' "{{/if}}$AG283_W"
ag283_case 2 'a name behind an inverted section' "{{^x}}$AG283_W"
ag283_case 2 'a name behind a comment of Mustache' "{{! prod }}$AG283_W"
ag283_case 2 'a name behind a comment of Go' "{{/* c */}}$AG283_W"
ag283_case 2 'a name behind an expression of Azure Pipelines' "\${{ if x }}$AG283_W"
ag283_case 2 'a name behind a dict with single quotes' "{'level': 'info'}$AG283_RDS"
ag283_batch listed 'a name behind what is a tag'

# The port of a server is not dropped where an expression stands in its place,
# and the word `port` is only itself.
req AG-283.2
ag283_case 1 'an expression for a port, then an @' "redis://$AG283_P:\${process.env.PORT || 6379}/0?x=a@localhost" "$AG283_P"
ag283_case 1 'a password that opens with the word port' "redis://user:port;x@$AG283_P"
ag283_batch ports 'a port written as an expression'

req AG-283.4
AG283_DOM=acme${h}made${h}up${o}io
AG283_AZ=database${o}windows${o}net
ag283_case - 'a variable in a JSON value' "{\"host\":\"\$DB_NAME${o}postgres${o}$AG283_AZ\"}"
ag283_case - 'a format slot in a dict' "{'host': '%s${o}$AG283_AZ' % name}"
ag283_case - 'an or as the first label' "redis://\${name || 'cache'}${o}$AG283_DOM"
ag283_case - 'a property of PHP as the first label' "redis://{\$this->name}${o}$AG283_DOM"
ag283_case - 'a bash expansion as the first label' "redis://\${NAME,,}${o}$AG283_DOM"
ag283_case - 'a printf of Helm in front of a cluster name' "redis://{{ printf \"%s-pg\" (include \"x\" .) }}${o}ns${o}svc${o}cluster${o}local"
ag283_case - 'an or in front of a word of a name' "https://\${env || 'dev'}-sql${o}$AG283_AZ"
ag283_case - 'a name in code behind ||' 'redis://${process.env.REDIS_HOST || config.redis.host}:6379'
ag283_case - 'a name in code behind ??' 'redis://${process.env.REDIS_HOST ?? config.redis.host}:6379'
ag283_case - 'a name in code in a ternary' 'redis://${x ? a.redis : config.redis.host}:6379'
ag283_case - 'a file a reference is read from' 'redis://${file(./c.json):db.host}:6379'
ag283_batch expressions 'an expression in braces'

# THE SHORT LISTS THEMSELVES (review round 7 of PR #293).
# {0} alone is a format string's slot, and a counter is told from it.
req AG-283.4
AG283_KV=redis${o}cache${o}windows${o}net
ag283_case - 'a format slot inside a label' "\"https://{0}-kv${o}$AG283_KV\""
ag283_case - 'a format slot as the first label' "redis://{0}${o}$AG283_DOM:6379"
ag283_case - 'a format slot in front of a domain of a provider' "Server={0}${o}$AG283_AZ;"
ag283_case - 'two format slots and one inside a label' "mongodb+srv://{0}:{1}@{2}-shard${o}abc12${o}mongodb${o}net"
ag283_case - 'a counter a label goes on behind' "^prod[0-9]{2}-sql${q}.database${q}.windows${q}.net\$"
# A port's marker that stands where a host does is a slot there, and ends nothing.
ag283_case - 'a slot named port as the first label' "redis://:\${REDIS_PORT}${o}$AG283_DOM:6379/0"
ag283_batch format 'a format string'

req AG-283.3
ag283_case 2 'a name behind a counter of one number' "[a-z]{2}${q}.$AG283_RDS"
ag283_case 2 'a name behind a counter behind a group' "(x|y){3}${q}.$AG283_RDS"
ag283_case 2 'a name behind a partial of Handlebars' "{{> partial }}$AG283_W"
ag283_case 2 'a name behind an elseif of Azure Pipelines' "\${{ elseif eq(x,'y') }}$AG283_W"
ag283_batch counted 'a name behind a counter or a tag'

# A DEFAULT WITHOUT QUOTES, as OpenTelemetry, Log4j, Hydra and Spring write it,
# and every item of a list there.
req AG-283.2
ag283_case 1 'a server a slot for the port of zero takes nothing from' "redis://$AG283_P:{0}/0?x=a@localhost"
ag283_case 1 'a default of env with :-' "redis://\${env:REDIS_HOST:-$AG283_P}:6379"
ag283_case 1 'a default of env with a colon' "jdbc:postgresql://\${env:DB_HOST:$AG283_P}:5432/app"
ag283_case 1 'a default of oc.env' "redis://\${oc.env:REDIS_HOST,$AG283_P}:6379/0"
ag283_case 1 'the second server of a list in a default' "jdbc:postgresql://\${DB_HOSTS:localhost:5432,$AG283_P:5432}/app"
ag283_case 1 'and behind a server with no dot' "redis://\${REDIS_NODES:cache1:6379,$AG283_P:6379}"
ag283_batch listdef 'a list in a default'

# --- what is read -----------------------------------------------------------

requirement AG-283.1 <<'REQ'
- text: `tools/check-servers.sh <repository> [<commit>]` reads every tracked
  file of that commit, HEAD when not named, from git's objects and never from
  the work tree: its bytes, whatever its type, encoding or git attributes, and
  its path. A symbolic link is read as the text of its target and is not
  followed. A submodule's path is read and its content is not, which the output
  says and which does not fail the check.
- from: AG-283
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-283.1'
req AG-283.1

ag283_repo read
ag283_file read "docs/$AG283_NEON_ID.md" 'nothing in it'
printf 'a\0b\0\377\376 %s \0\n' "$AG283_NEON" > "$AG283/read/blob.bin"
ag283_file read uv.lock "url = \"redis://$AG283_HOST\""
ag283_file read utf8.txt "naïve café — $AG283_NEON"
printf 'x\r\n%s\r\n' "$AG283_NEON" > "$AG283/read/crlf.txt"
ln -s "../$AG283_NEON" "$AG283/read/link"
ln -s /nowhere/at/all "$AG283/read/dangling"
ag283_file read .gitattributes 'hidden.txt binary -diff export-ignore filter=none working-tree-encoding=UTF-16'
ag283_file read plain.txt 'nothing'
ag283_commit read
# git add would run the attributes, so the file they name is added without.
printf '%s\n' "$AG283_NEON" > "$AG283/read/hidden.txt"
ag283_git read update-index --add --cacheinfo "100644,$(ag283_git read hash-object -w --no-filters hidden.txt),hidden.txt"
ag250_commit "$AG283/read"
ag283_git read update-index --add --cacheinfo "160000,$(ag283_git read rev-parse HEAD),vendor/$AG283_POOLER"
ag283_git read update-index --add --cacheinfo "160000,$(ag283_git read rev-parse HEAD),vendor/sub"
ag250_commit "$AG283/read"
# What the work tree holds is not what is read.
ag283_file read untracked.txt "$AG283_NEON"
ag283_file read plain.txt "$AG283_NEON"
ag283_run read
ag283_finds 'a name in a file path' "docs/***.md (the path itself)" 2
ag283_finds 'a name in a binary file' 'blob.bin:1' 2
ag283_finds 'a name in a lock file' 'uv.lock:1' 1
ag283_finds 'a name in a UTF-8 file' 'utf8.txt:1' 2
ag283_finds 'a name in a file with CRLF line endings' 'crlf.txt:2' 2
ag283_finds 'a name in the text of a link' 'link:1' 2
ag283_finds 'a file git attributes would hide' 'hidden.txt:1' 2
ag283_finds 'a name in the path of a submodule' 'vendor/*** (the path itself)' 2
holds 'the submodule is named as not read' "$AG283_OUT" 'note   vendor/sub: a submodule, so its content is not read'
ag283_silent 'a link to nowhere' 'dangling'
ag283_silent 'a file changed in the work tree and not committed' 'plain.txt'
ag283_silent 'an untracked file' 'untracked.txt'
ag283_leak 'every kind of file' "$AG283_NEON" "$AG283_HOST" "$AG283_POOLER"

ag283_repo sub
ag283_file sub a.txt 'nothing'
ag283_commit sub
ag283_git sub update-index --add --cacheinfo "160000,$(ag283_git sub rev-parse HEAD),vendor"
ag250_commit "$AG283/sub"
ln -s /nowhere "$AG283/sub/dangling"
ag283_commit sub
ag283_run sub
tok 'a submodule and a link to nowhere do not fail the check' 'exit 0' "exit $AG283_ST"

# A file that had the name before, and a commit that leaves it be.
ag283_repo before
ag283_file before old.txt "$AG283_NEON"
ag283_commit before
ag283_file before new.txt 'nothing'
ag283_commit before
ag283_run before
ag283_finds 'a file that had the name before the change' 'old.txt:1' 2

# The head of a pull request, and the merge of it into its base.
ag283_repo merge
ag283_file merge old.txt "$AG283_NEON"
ag283_commit merge
ag283_git merge checkout -q -b topic
ag283_file merge topic.txt 'nothing'
ag283_commit merge
ag283_git merge checkout -q main
ag283_git merge rm -q old.txt
ag283_commit merge
AG283_MERGE=$(ag283_git merge merge-tree --write-tree main topic)
AG283_MERGE=$(ag283_git merge -c user.name=fixture -c user.email=fixture@example.invalid \
  commit-tree "$AG283_MERGE" -p main -p topic -m merge)
ag283_run merge "$AG283_MERGE"
tok 'the merge result of the fixture holds no name' 'exit 0' "exit $AG283_ST"
ag283_run merge topic
ag283_finds 'a name in the head commit and not in the merge result' 'old.txt:1' 2
ag283_run merge
tok 'no commit named is HEAD' 'exit 0' "exit $AG283_ST"

# --- what the output never shows --------------------------------------------

requirement AG-283.5 <<'REQ'
- text: A finding is a path, a line and the rule. The output shows no server
  name and no part that says whose it is: a path is printed with every word
  that holds a name found anywhere in the commit masked, and every word that a
  label of one, or the company's domain, stands whole in, or stands in at all
  when it is as long as the env guard looks for inside other words, a word any
  path holds aside, one that writes a name by a code is not shown, and no error, no
  trace of the shell and no refusal of the configuration shows one. A path is
  untrusted text: nothing in it reaches the output as a line of its own or as a
  workflow command.
- from: AG-283
- kind: defect-permitting
- status: active
- direction: refuse-only: it is about what a finding shows, and there is none
  where nothing is found
REQ
shape_pin 'AG-283.5:refuse-only'
req AG-283.5

ag283_repo mask
# Each of these has a finding of its own, so that its path is printed.
ag283_file mask "dumps/$AG283_NEON_ID-dump.txt" "$AG283_PRIVATE"
ag283_file mask "x/${AG283_REF^^}/a.txt" "$AG283_PRIVATE"
ag283_file mask names.txt "$AG283_NEON" "db$o$AG283_REF${o}supabase${o}co"
ag283_file mask "backup/$AG283_NEON.txt" "$AG283_PRIVATE"
ag283_commit mask
ag283_run mask
tok 'the fixture is found' 'exit 1' "exit $AG283_ST"
ag283_finds 'a path that holds a name is shown with it masked' 'backup/***.txt:1' 1
ag283_finds 'and one that holds the first part of a name' 'dumps/***.txt:1' 1
ag283_finds 'and one that holds the project id, in capitals' 'x/***/a.txt:1' 1
ag283_leak 'names that stand in other paths' "$AG283_NEON" "$AG283_REF"

# A NAME IN A PATH IS MASKED HOWEVER IT IS WRITTEN. Each path has a finding of
# its own, so that it is printed.
ag283_repo paths
AG283_U=b$'\xc3\xbc'cher${h}made${h}up
ag283_file paths "dumps/$AG283_RDS-2026${o}sql" "$AG283_PRIVATE"
ag283_file paths "x/$AG283_U/a.txt" "redis://db$o$AG283_U${o}io"
ag283_file paths "conf/acme${h}made${h}up/a.txt" "redis://db$o$AG283_IO"
ag283_file paths "enc/ep%2Dquiet%2Dmade%2D""a1b2c3d4.txt" "$AG283_PRIVATE"
ag283_file paths "enc2/northwind%2Ec1a2b3d4e5f6%2E$AG283_R%2Erds%2E""amazonaws%2Ecom" "$AG283_PRIVATE"
ag283_file paths names.txt "$AG283_NEON_ID"
ag283_commit paths
ag283_run paths
ag283_finds 'a name a date follows, in a path' 'dumps/***.sql:1' 1
ag283_finds 'a name outside ASCII, in a path' 'x/***/a.txt:1' 1
ag283_finds "the company's domain of a server, in a path" 'conf/***/a.txt:1' 1
ag283_finds 'a name a path writes by a code: the path is not shown' '<a path that holds a name>:1' 1
lacks 'no part of a coded path is shown' "$AG283_OUT" 'enc2/'
ag283_leak 'every one of these paths' "$AG283_RDS" "$AG283_U" "$AG283_HOST" "acme${h}made${h}up" \
  "ep%2Dquiet" "$AG283_NEON_ID" "cher${h}made"

# A PATH STILL SAYS WHERE TO LOOK: a word any path holds is no part of a name
# that is hidden, and a label hides a whole word alone.
ag283_repo words
ag283_file words app/application/mapper.py "redis://x${o}app${o}io"
ag283_file words src/cache_utils/test_cache.py "redis://cache${o}local"
ag283_file words tools/acmeish.py "redis://db${o}acme${o}io"
ag283_commit words
ag283_run words
ag283_finds 'a path of generic words is shown as it is' 'app/application/mapper.py:1' 1
ag283_finds 'and one that holds a generic label' 'src/cache_utils/test_cache.py:1' 1
ag283_finds 'a label inside a longer word hides nothing' 'tools/acmeish.py:1' 1

# A part as long as the env guard looks for inside other words is hidden there
# too; a word any path holds, however long, never.
ag283_repo glued
ag283_file glued "dump$AG283_REF.sql" "db$o$AG283_REF${o}supabase${o}co"
ag283_file glued "d/old$AG283_NEON_ID.txt" "$AG283_NEON_ID"
ag283_file glued "backup20260101northwind.sql" "northwind${o}c1a2b3d4e5f6$o$AG283_R${o}rds${o}amazonaws${o}com"
ag283_file glued deploy/default/postgres.yaml "redis://postgres${o}default${o}svc${o}cluster${o}local"
ag283_commit glued
ag283_run glued
ag283_finds 'a project id glued to a word' '***.sql:1' 2
ag283_finds 'an endpoint glued to one' 'd/***.txt:1' 2
ag283_finds 'generic words of a path are shown' 'deploy/default/postgres.yaml:1' 1
ag283_leak 'glued names' "$AG283_REF" "$AG283_NEON_ID" northwind

# A path that would be a command. The newline and `::` are the path's own.
ag283_repo command
AG283_EVIL=$'a\n::error::owned\n##[error]x`\e[31m.txt'
printf '%s\n' "$AG283_PRIVATE" > "$AG283/command/$AG283_EVIL"
ag283_commit command
ag283_run command
tok 'the fixture is found' 'exit 1' "exit $AG283_ST"
tok 'no line of the output opens a workflow command' '0' \
  "$(printf '%s\n' "$AG283_OUT" | grep -cE '^[[:space:]]*::')"
lacks 'no :: stands anywhere in it' "$AG283_OUT" '::'
lacks 'nor the older form of a command' "$AG283_OUT" '##['
lacks 'no backtick, which would close the summary block' "$AG283_OUT" '`'
lacks 'no escape character' "$AG283_OUT" $'\e'
tok 'the finding is one line' '1' "$(printf '%s\n' "$AG283_OUT" | grep -c '^found  ')"

ag283_repo traced
ag283_file traced a.txt "$AG283_NEON"
ag283_file traced .claude/agent-guards.json \
  "{\"server_exceptions\": [{\"name\": \"$AG283_HOST\", \"reason\": \"made up\"}]}"
ag283_commit traced
AG283_OUT=$(bash -x "$HOOKS/tools/check-servers.sh" "$AG283/traced" 2>"$AG283/err"); AG283_ST=$?
AG283_ERR=$(< "$AG283/err")
tok 'with bash -x it finds the same' 'exit 1' "exit $AG283_ST"
ag283_leak 'with bash -x' "$AG283_NEON" "$AG283_HOST"
AG283_OUT=$(env SHELLOPTS=xtrace:verbose bash "$HOOKS/tools/check-servers.sh" "$AG283/traced" 2>"$AG283/err")
AG283_ERR=$(< "$AG283/err")
ag283_leak 'with SHELLOPTS set to trace' "$AG283_NEON" "$AG283_HOST"

# The reader holds the names while it judges. What surrounds it takes its stdout
# and stderr into files, so a trace shows them when it goes to a third.
AG283_OUT=$(BASH_XTRACEFD=3 bash -x "$HOOKS/tools/check-servers.sh" "$AG283/traced" 2>"$AG283/err" 3>&1)
AG283_ERR=$(< "$AG283/err")
ag283_leak 'with the trace sent to a third output' "$AG283_NEON" "$AG283_HOST"

# AN ERROR FORCED INSIDE THE PROGRAM, in a copy of the tree, at a point where it
# holds the names: what is raised carries one.
ag283_copy() {  # ag283_copy <name> -- the hooks tree the check runs from, copied
  rm -rf -- "$AG283/$1"
  mkdir -p "$AG283/$1"
  cp -R "$HOOKS/tools" "$HOOKS/lib" "$HOOKS/env-guard" "$AG283/$1/"
}
ag283_copy forced
sed -i 's/^\( *\)findings = \[f for f in findings if not excepted\.intersection(f\[3\])\]$/\1raise ValueError(findings[0][3])/' \
  "$AG283/forced/tools/servercheck.py"
AG283_OUT=$(bash "$AG283/forced/tools/check-servers.sh" "$AG283/traced" 2>"$AG283/err"); AG283_ST=$?
AG283_ERR=$(< "$AG283/err")
tok 'the forced error fails the check as one it could not make' \
  'server check: cannot check: unexpected ValueError|exit 2' \
  "$(printf '%s' "$AG283_OUT" | tail -n 1)|exit $AG283_ST"
ag283_leak 'an error forced inside the program' "$AG283_NEON"

ag283_objects() {  # ag283_objects <name> -- a clean repository, its objects loose
  ag283_repo "$1"
  ag283_file "$1" a.txt 'alpha'
  ag283_file "$1" sub/b.txt 'beta'
  ag283_commit "$1"
}
ag283_object() {  # ag283_object <name> <path in HEAD> -- the loose object's file
  local oid
  oid=$(ag283_git "$1" rev-parse "HEAD:$2")
  printf '%s' "$AG283/$1/.git/objects/${oid:0:2}/${oid:2}"
}
requirement AG-283.10 <<'REQ'
- text: The check finishes well within its job's time whatever a tracked file
  holds: a very long line, very many addresses or names, a long run of one
  character, a brace of many pieces, as a minified script has. It lists no more than 100 findings, 100 submodules and 100 unreadable
  files, and counts every finding and unreadable file.
- from: AG-283
- kind: defect-permitting
- status: active
- direction: static: it drives the check over such files under a time limit
REQ
shape_pin 'AG-283.10:static'
req AG-283.10

# A LONG LINE IS READ AS FAST AS A SHORT ONE, so that no file, a minified or a
# binary one, holds the check past its job's time. Each of these lines took
# minutes while a run of characters was searched once for each part of it.
ag283_repo long
python3 -I -c 'import sys
with open(sys.argv[1], "w") as f:
    f.write("a" + ".js" * 200000 + " x://\n")
    f.write(("red" + "-cmadeup0123456789abc.") * 20000 + "\n")' "$AG283/long/min.js"
ag283_commit long
AG283_OUT=$(timeout 60 bash "$HOOKS/tools/check-servers.sh" "$AG283/long" 2>&1); AG283_ST=$?
tok 'very long runs are read within a minute' 'exit 1' "exit $AG283_ST"

ag283_repo crowded
python3 -I -c 'import sys
with open(sys.argv[1] + "/addresses", "w") as f:
    f.write("redis://a," * 20000 + "\n")
with open(sys.argv[1] + "/backslashes", "w") as f:
    f.write("\\" * 1000000 + " x://\n")
base = "acme-made-up" + chr(46) + "io"
with open(sys.argv[1] + "/queries", "w") as f:
    f.write(("redis://a?host=b" + chr(46) + "io&") * 4000 + "\\n")
for n in range(100):
    with open(sys.argv[1] + "/" + "p" * 200 + "-%03d" % n, "w") as f:
        for i in range(200):
            f.write("redis://h%d-%d." % (n, i) + base + "\n")' "$AG283/crowded"
ag283_commit crowded
AG283_OUT=$(timeout 60 bash "$HOOKS/tools/check-servers.sh" "$AG283/crowded" 2>&1); AG283_ST=$?
tok 'thousands of names, addresses and backslashes are read within a minute' 'exit 1' "exit $AG283_ST"
tok 'and it says how many places it found' \
  'server check: 103 files read, 20001 found, 0 could not be read' "$(printf '%s' "$AG283_OUT" | tail -n 1)"

# MANY ADDRESSES IN ONE LINE COST ABOUT WHAT THEY COST IN LINES OF THEIR OWN.
# The limit is a ratio and not a number of seconds. A check that reads each
# address to the end of its line took 60 s or more over the queries above on
# most machines and less on a fast one, where nothing went red. That check is
# quick over short lines, so what those cost says how fast the machine is.
# CPU time and not the wall clock, for the reason GH-293.sh gives. Measured: one
# line costs less than twice what the short ones do, and about 100 times as much
# when each address is read to the end, so the bound of 20 is far from both.
ag283_repo apart
ag283_repo joined
python3 -I -c 'import sys
address = "redis://a?host=b" + chr(46) + "io&"
for path, end in ((sys.argv[1], "\n"), (sys.argv[2], "")):
    with open(path, "w") as f:
        f.write((address + end) * 4000 + "\n")' "$AG283/apart/queries" "$AG283/joined/queries"
ag283_commit apart
ag283_commit joined
ag283_cost() {  # ag283_cost <name> -- AG283_OUT, AG283_ST and AG283_MS, the check's CPU time in ms
  local cpu TIMEFORMAT='%3U %3S'
  { time timeout 60 bash "$HOOKS/tools/check-servers.sh" "$AG283/$1" > "$AG283/out" 2>&1; } 2> "$AG283/cpu"
  AG283_ST=$?
  AG283_OUT=$(< "$AG283/out")
  cpu=$(tail -n 1 "$AG283/cpu")
  cpu=${cpu//[!0-9 ]/}
  AG283_MS=$(( 10#${cpu% *} + 10#${cpu#* } ))
}
ag283_cost apart
AG283_APART=$AG283_MS
tok 'four thousand addresses in lines of their own are read' \
  'exit 1, server check: 1 files read, 4000 found, 0 could not be read' \
  "exit $AG283_ST, $(tail -n 1 <<< "$AG283_OUT")"
ag283_cost joined
tok 'and so are the same ones in one line, a finding a line' \
  'exit 1, server check: 1 files read, 1 found, 0 could not be read' \
  "exit $AG283_ST, $(tail -n 1 <<< "$AG283_OUT")"
tok 'which costs at most 20 times as much' 'yes' \
  "$([ "$AG283_MS" -le "$((AG283_APART * 20))" ] && echo yes || echo "no: $AG283_MS ms of CPU, against $AG283_APART")"

# A BRACE IS READ IN ONE PASS, whatever it holds. A first pattern for what a
# slot holds tried every way of cutting a brace that it did not know: each
# repeat below doubled the time, and twenty-odd keys of a minified script held
# the check past its job's time.
ag283_repo braces
python3 -I -c 'import sys
n = 60
keys = ",".join("k%d:%d" % (i, i) for i in range(26)) + ",z:" + chr(39) + "x y!" + chr(39)
bodies = [keys, "a" + ":" * n + " !", "a" + "/." * n + " !", "a" + " .b" * n + " !",
          "a" + ".b" * n + " !", "a" + " b" * n + " !", "a" + "|b" * n + " !"]
with open(sys.argv[1], "w") as f:
    for body in bodies:
        f.write("fetch(\"https://x.invalid\");var o={" + body + "}\n")' "$AG283/braces/min.js"
ag283_commit braces
AG283_OUT=$(timeout 60 bash "$HOOKS/tools/check-servers.sh" "$AG283/braces" 2>&1); AG283_ST=$?
tok 'braces of many pieces are read within a minute' 'exit 0' "exit $AG283_ST"
holds 'and the file was read' "$AG283_OUT" '1 files read, 0 found'

# A SUBMODULE AND AN UNREADABLE FILE HAVE A LINE EACH, and no more than 100.
ag283_repo lines
for ((i = 0; i < 101; i++)); do ag283_file lines "f/$i" "$i"; done
ag283_commit lines
for ((i = 0; i < 101; i++)); do
  ag283_git lines update-index --add --cacheinfo "160000,$(ag283_git lines rev-parse HEAD),sub/$i"
done
ag250_commit "$AG283/lines"
# Each blob's loose object is taken away, and no tree's or commit's.
for ((i = 0; i < 101; i++)); do rm -f -- "$(ag283_object lines "f/$i")"; done
ag283_run lines
tok 'no more than 100 submodules are listed' '100' "$(printf '%s\n' "$AG283_OUT" | grep -c '^note ')"
tok 'nor more than 100 unreadable files' '100' "$(printf '%s\n' "$AG283_OUT" | grep -c '^cannot ')"
holds 'and all of them are counted' "$AG283_OUT" '0 found, 101 could not be read'

# However much is found, the log stays short enough for a step summary.
ag283_repo many
for ((i = 0; i < 101; i++)); do printf '%s\n' "$AG283_PRIVATE"; done > "$AG283/many/a.txt"
printf '%s %s\n' "$AG283_PRIVATE" "$AG283_PRIVATE" > "$AG283/many/b.txt"
ag283_commit many
ag283_run many
tok 'no more than 100 findings are listed' '100' "$(printf '%s\n' "$AG283_OUT" | grep -c '^found  a')"
tok 'and the rest are counted, one a place and rule' \
  'found  ... and 2 more|server check: 2 files read, 102 found, 0 could not be read' \
  "$(printf '%s' "$AG283_OUT" | tail -n 2 | paste -sd '|' -)"

# --- could not check --------------------------------------------------------

requirement AG-283.6 <<'REQ'
- text: The check has three results: exit 0, clean; exit 1, found; exit 2,
  could not check. It could not check when a folder is not the top folder of a
  git repository, the commit is not there, the list of its files cannot be
  read, an object is missing, damaged or not the content it is named for, its
  configuration is refused or cannot be followed, or anything else went wrong.
- from: AG-283
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-283.6'
req AG-283.6

ag283_cannot() {  # ag283_cannot <label> <what it says> -- of the last run
  if [ "$AG283_ST" = 2 ] && [[ $AG283_OUT == *"$2"* ]]; then
    pass refuse 'cannot   %s' "$1"
  else
    fail refuse '%s\n         wanted exit 2 and |%s|, got exit=%s\n         it said |%s|' \
      "$1" "$2" "$AG283_ST" "$AG283_OUT"
  fi
}
ag283_objects clean
ag283_run clean
tok 'a clean repository passes' 'exit 0' "exit $AG283_ST"
ag283_silent 'a repository that names no server' 'a.txt'
holds 'and says what it read' "$AG283_OUT" 'server check: 2 files read, 0 found, 0 could not be read'

ag283_objects missing
rm -f -- "$(ag283_object missing a.txt)"
ag283_run missing
ag283_cannot 'a missing object' 'cannot a.txt: its content cannot be read from the repository'
holds 'and the other files are read all the same' "$AG283_OUT" '1 files read, 0 found, 1 could not be read'

ag283_objects damaged
AG283_OBJ=$(ag283_object damaged a.txt)
chmod u+w "$AG283_OBJ"
printf 'not zlib' > "$AG283_OBJ"
ag283_run damaged
ag283_cannot 'a damaged object' 'cannot a.txt:'

ag283_objects swapped
AG283_OBJ=$(ag283_object swapped a.txt)
chmod u+w "$AG283_OBJ"
python3 -I -c 'import sys, zlib; open(sys.argv[1], "wb").write(zlib.compress(b"blob 6\0omega\n"))' "$AG283_OBJ"
ag283_run swapped
ag283_cannot 'an object that is not the content it is named for' 'cannot a.txt:'

ag283_objects listless
rm -f -- "$(ag283_object listless sub)"
ag283_run listless
ag283_cannot 'a file list that cannot be read' "server check: cannot check: the list of the commit's files cannot be read"

rm -rf -- "$AG283/not-git"
mkdir -p "$AG283/not-git"
AG283_OUT=$(GIT_CEILING_DIRECTORIES=$AG283 bash "$HOOKS/tools/check-servers.sh" "$AG283/not-git" 2>&1); AG283_ST=$?
ag283_cannot 'a folder that is not a git repository' 'cannot check: the folder is not the top folder of a git repository'
ag283_run clean/sub
ag283_cannot 'a folder below the top one' 'cannot check: the folder is not the top folder of a git repository'
ag283_run clean no-such-commit
ag283_cannot 'a commit that is not there' 'cannot check: the commit to check is not in the repository'
ag283_run clean ''
ag283_cannot 'an empty commit name' 'cannot check: the commit to check is not in the repository'
AG283_OUT=$(GIT_DIR=$AG283/read/.git bash "$HOOKS/tools/check-servers.sh" "$AG283/clean" 2>&1); AG283_ST=$?
tok 'a GIT_DIR in the environment does not choose what is read' 'exit 0' "exit $AG283_ST"

ag283_copy broken
printf 'def (\n' >> "$AG283/broken/tools/servercheck.py"
AG283_OUT=$(bash "$AG283/broken/tools/check-servers.sh" "$AG283/clean" 2>&1); AG283_ST=$?
ag283_cannot 'a program that does not run' 'cannot check:'
ag283_copy silent
printf '%s\n' 'import os, sys' 'if sys.argv[1] == "scan":' '    sys.exit(1)' \
  'os.makedirs(sys.argv[4] + "/config")' 'open(sys.argv[4] + "/commit", "w").write("x")' \
  > "$AG283/silent/tools/servercheck.py"
AG283_OUT=$(bash "$AG283/silent/tools/check-servers.sh" "$AG283/clean" 2>&1); AG283_ST=$?
ag283_cannot 'a program that ends without a verdict' 'cannot check: the program ended without a verdict'
AG283_OUT=$(bash "$HOOKS/tools/check-servers.sh" 2>&1); AG283_ST=$?
tok 'no argument is a usage line and exit 2' 'exit 2' "exit $AG283_ST"

# --- exceptions --------------------------------------------------------------

requirement AG-283.7 <<'REQ'
- text: `server_exceptions` in the checked commit's `.claude/agent-guards.json`,
  read by `cs_config`, lists exact server names, each with a reason. An
  excepted name passes, in the configuration file too, without regard to letter
  case, and covers that name alone: neither its first part nor another name. A
  name written with a slot in it is the name without the slot's label, and one
  read two ways behind a backslash is excepted by either. An
  entry with no name or reason, an empty reason, a name that is not one exact
  server name, an unknown key or a name given twice refuses the whole file, and
  the message gives the entry's position and never its name. An unknown key
  anywhere in the file is named only when it reads as a key.
- from: AG-283
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-283.7'
req AG-283.7

ag283_config() {  # ag283_config <name> <JSON> [path] -- commit it as the configuration
  ag283_file "$1" "${3:-.claude/agent-guards.json}" "$2"
  ag283_commit "$1"
}
ag283_except() {  # ag283_except <server name>... -- the key excepting these
  local name sep=
  printf '{"server_exceptions": ['
  for name in "$@"; do printf '%s{"name": "%s", "reason": "made up"}' "$sep" "$name"; sep=', '; done
  printf ']}'
}
ag283_repo excepted
ag283_file excepted a.txt "$AG283_NEON" "[redis://$AG283_HOST]" "postgres$o$AG283_REF" "$AG283_PRIVATE" \
  "redis://$AG283_HOST{suffix}"
ag283_config excepted "$(ag283_except "${AG283_NEON^^}" "$AG283_HOST" "$AG283_REF" "${AG283_PRIVATE#redis://}")"
ag283_run excepted
tok 'excepted names pass, in a file and in the configuration file itself' \
  'server check: 2 files read, 0 found, 0 could not be read|exit 0' \
  "$(printf '%s' "$AG283_OUT" | tail -n 1)|exit $AG283_ST"

ag283_repo partly
ag283_file partly full.txt "$AG283_NEON"
ag283_file partly part.txt "$AG283_NEON_ID"
ag283_file partly other.txt "$AG283_RDS"
ag283_config partly "$(ag283_except "$AG283_NEON")"
ag283_run partly
ag283_silent 'the excepted full name' 'full.txt'
ag283_finds 'its own first part alone is not excepted' 'part.txt:1' 2
ag283_finds 'nor is another name' 'other.txt:1' 2
ag283_config partly "$(ag283_except "$AG283_NEON_ID")"
ag283_run partly
ag283_silent 'an excepted first part' 'part.txt'
ag283_finds 'does not cover the full name' 'full.txt:1' 2

# A name written with a slot is excepted by the name without the slot's label,
# and one written by a code by the name the code spells.
ag283_repo slotted
ag283_file slotted a.txt "redis://db$o\$REGION$o$AG283_IO" "?r=https%3A%2F%2F$AG283_REF${o}supabase${o}co"
ag283_commit slotted
ag283_run slotted
ag283_finds 'a name with a slot in it' 'a.txt:1' 1
ag283_finds 'a name behind a code' 'a.txt:2' 2
ag283_config slotted "$(ag283_except "db$o$AG283_IO" "$AG283_REF${o}supabase${o}co")"
ag283_run slotted
tok 'both are excepted by the names they spell' 'exit 0' "exit $AG283_ST"

# A name behind a backslash and a letter is read with the letter and without
# it, and excepted by either: the file may be a Windows path or a string.
AG283_WIN=northwind${o}c1a2b3d4e5f6${o}$AG283_R${o}rds${o}amazonaws${o}com
ag283_repo twice
ag283_file twice win.txt "C:\\dumps\\$AG283_WIN.sql"
ag283_file twice json.txt "\"see\\n$AG283_RDS\""
ag283_file twice b.txt "\\b$AG283_WIN"
ag283_commit twice
ag283_run twice
ag283_finds 'a full name in a Windows path' 'win.txt:1' 2
ag283_finds 'and one behind a written newline' 'json.txt:1' 2
ag283_config twice "$(ag283_except "$AG283_WIN" "$AG283_RDS")"
ag283_run twice
tok 'each is excepted by its name' 'exit 0' "exit $AG283_ST"

# WHAT IS FOUND IS THE NAME, whatever stands behind it: an exception for the
# server's name covers each of these lines.
req AG-283.7
ag283_repo ended
AG283_H=db${o}$AG283_IO
# A name with a slot inside a label.
AG283_LABELLED="db.prod-\${N}-ro${o}$AG283_IO"
ag283_file ended a.txt "redis://$AG283_H<br>text" "redis://$AG283_H{path}" "redis://$AG283_H\${SUFFIX}" \
  "https://x${o}invalid/?u=redis://$AG283_H%3A6379%2F0" "postgresql:///d?host=$AG283_H${q}u0026port=5432" \
  "redis://$AG283_H</p>" "redis://$AG283_LABELLED"
ag283_commit ended
ag283_run ended
tok 'the seven lines are found' '7' "$(printf '%s\\n' "$AG283_OUT" | grep -c '^found  a')"
ag283_config ended "$(ag283_except "$AG283_H")"
ag283_run ended
tok 'and one exception for the name covers them' 'exit 0' "exit $AG283_ST"

# WHERE IT IS NOT SURE, BOTH READINGS ARE TAKEN: first.last:12 may be a server
# with its port, or a user and the start of a password. Excepting the one leaves
# the server behind the @ found.
ag283_repo both
ag283_file both a.txt "redis://first${o}last:12)3@$AG283_IO"
ag283_config both "$(ag283_except "first${o}last")"
ag283_run both
ag283_finds 'the server behind a user read as a server too' 'a.txt:1' 1
ag283_config both "$(ag283_except "first${o}last" "$AG283_IO")"
ag283_run both
tok 'and excepting both passes the line' 'exit 0' "exit $AG283_ST"

# The file as a checkout reads it, through a linked .claude.
ag283_repo linked
ag283_file linked a.txt "$AG283_NEON"
ag283_file linked shared/cfg/agent-guards.json "$(ag283_except "$AG283_NEON")"
ln -s shared/cfg "$AG283/linked/.claude"
ag283_commit linked
ag283_run linked
tok 'exceptions behind a linked .claude are read' 'exit 0' "exit $AG283_ST"
rm "$AG283/linked/.claude"
ln -s /etc "$AG283/linked/.claude"
ag283_commit linked
ag283_run linked
ag283_cannot 'a configuration behind a link that leaves the repository' \
  "cannot check: the commit's .claude/agent-guards.json cannot be followed to a file"

ag283_repo uncommitted
ag283_file uncommitted a.txt "$AG283_NEON"
ag283_commit uncommitted
ag283_file uncommitted .claude/agent-guards.json "$(ag283_except "$AG283_NEON")"
ag283_run uncommitted
ag283_finds 'an exception that is not committed is none' 'a.txt:1' 2

ag283_repo malformed
ag283_config malformed '{"server_exceptions": ['
ag283_run malformed
ag283_cannot 'a configuration that is not JSON' "cannot check: the commit's configuration is refused"

# EVERY WAY AN ENTRY IS REFUSED, and every place the message is printed: this
# check, the reader on its own, a hook's refusal, the session report and the
# config check. The name is in the entry, and once as a key of it.
# A gh that answers nothing, so that the report does not wait on the network.
mkdir -p "$AG283/gh"
printf '#!/bin/sh\nexit 1\n' > "$AG283/gh/gh"
chmod +x "$AG283/gh/gh"
ag283_refusal() {  # ag283_refusal <label> <what is wrong> <JSON>
  local label=$1 wrong=$2 where out
  ag283_repo refused
  ag283_file refused .claude/agent-guards.json "$3"
  ag283_commit refused
  ag283_run refused
  ag283_cannot "$label" "$wrong"
  ag283_leak "$label, in this check" "$AG283_HOST"
  for where in reader hook report config-check; do
    case $where in
      reader) out=$(cd "$AG283/refused" && CLAUDE_PROJECT_DIR="$AG283/refused" bash -c \
                '. "$1" && cs_config server_exceptions' x "$HOOKS/lib/command-scan.sh" 2>&1) ;;
      hook) out=$(printf '{"tool_name":"Write","tool_input":{"file_path":"%s/a.txt","content":"x"}}' \
              "$AG283/refused" | CLAUDE_PROJECT_DIR="$AG283/refused" "$HOOKS/append-only-docs-edit.sh" 2>&1) ;;
      report) out=$(cd "$AG283/refused" && CLAUDE_PROJECT_DIR="$AG283/refused" PATH="$AG283/gh:$PATH" \
                ag250_isolated bash "$HOOKS/report-stale-branches.sh" 2>&1 < /dev/null) ;;
      config-check) out=$(bash "$HOOKS/tools/check-config.sh" "$AG283/refused" 2>&1) ;;
    esac
    # The report reads no configuration, so it has nothing to say of this one.
    [ "$where" = report ] || holds "$label: the $where says what is wrong" "$out" "$wrong"
    lacks "$label: the $where does not show the name" "$out" "$AG283_HOST"
    lacks "$label: nor its first part" "$out" "$AG283_M"
  done
}
# The name's first part is one the leak check can ask about.
AG283_M=quokkamadeup
AG283_HOST=$AG283_M${o}acme${h}made${h}up${o}io
AG283_E="{\"name\": \"$AG283_HOST\""
ag283_refusal 'an entry with no reason' 'server_exceptions[0] has no reason' \
  "{\"server_exceptions\": [$AG283_E}]}"
ag283_refusal 'an empty reason' 'server_exceptions[0].reason is empty or is not text' \
  "{\"server_exceptions\": [$AG283_E, \"reason\": \"  \"}]}"
ag283_refusal 'a reason that is not text' 'server_exceptions[0].reason is empty or is not text' \
  "{\"server_exceptions\": [$AG283_E, \"reason\": 1}]}"
ag283_refusal 'no name' 'server_exceptions[0] has no name' \
  "{\"server_exceptions\": [{\"reason\": \"$AG283_HOST\"}]}"
ag283_refusal 'a pattern' 'server_exceptions[0].name is not one exact server name' \
  "{\"server_exceptions\": [{\"name\": \"*.$AG283_HOST\", \"reason\": \"r\"}]}"
ag283_refusal 'a suffix' 'server_exceptions[0].name is not one exact server name' \
  "{\"server_exceptions\": [{\"name\": \".$AG283_HOST\", \"reason\": \"r\"}]}"
ag283_refusal 'an unknown key in an entry' 'server_exceptions[1] has an unknown key' \
  "{\"server_exceptions\": [{\"name\": \"a${o}invalid\", \"reason\": \"r\"}, {\"$AG283_HOST\": \"r\"}]}"
ag283_refusal 'a name given twice' 'server_exceptions[1] names the same server as server_exceptions[0]' \
  "{\"server_exceptions\": [$AG283_E, \"reason\": \"r\"}, {\"name\": \"${AG283_HOST^^}\", \"reason\": \"r\"}]}"
ag283_refusal 'an entry that is the name' 'server_exceptions[0] is not an object' \
  "{\"server_exceptions\": [\"$AG283_HOST\"]}"
ag283_refusal 'an object in the place of the list' 'server_exceptions is not a list' \
  "{\"server_exceptions\": {\"$AG283_HOST\": \"r\"}}"
# A NAME WRITTEN AT THE WRONG LEVEL IS A KEY NOBODY KNOWS, and these logs are
# public. A key is named only when it reads as one.
AG283_HIDDEN='(not shown, as it does not read as a key)'
ag283_refusal 'a name as a key at the top' "the unknown key $AG283_HIDDEN" \
  "{\"$AG283_HOST\": \"made up\"}"
ag283_refusal 'a name as a key of uv_groups' "uv_groups has the unknown key $AG283_HIDDEN" \
  "{\"uv_groups\": {\"$AG283_HOST\": \"made up\"}}"
ag283_refusal 'a name as a key of a folder entry' "protected_folders[0] has the unknown key $AG283_HIDDEN" \
  "{\"protected_folders\": [{\"path\": \"docs\", \"kind\": \"dev-log\", \"$AG283_HOST\": 1}]}"
AG283_M=$AG283_REF
AG283_HOST=$AG283_REF
ag283_refusal 'a project id as a key' "the unknown key $AG283_HIDDEN" "{\"$AG283_REF\": 1}"
ag283_repo typo
ag283_config typo '{"server_exception": []}'
ag283_run typo
ag283_cannot 'a mistyped key is still named' 'the unknown key server_exception'
AG283_HOST=db${o}$AG283_IO
AG283_M=made${h}up

ag283_repo answer
ag283_config answer "$(ag283_except one.invalid two.invalid)"
tok 'the reader answers with the names, one a line' 'one.invalid|two.invalid' \
  "$(CLAUDE_PROJECT_DIR="$AG283/answer" bash -c '. "$1" && cs_config server_exceptions' x \
       "$HOOKS/lib/command-scan.sh" 2>&1 | paste -sd '|' -)"
tok 'and with nothing for a file without the key' '' \
  "$(CLAUDE_PROJECT_DIR="$REPO_ROOT" bash -c '. "$1" && cs_config server_exceptions' x \
       "$HOOKS/lib/command-scan.sh" 2>&1)"
tok 'a valid key leaves the hooks their verdicts' 'exit 0' \
  "exit $(printf '{"tool_name":"Write","tool_input":{"file_path":"%s/a.txt","content":"x"}}' "$AG283/answer" \
       | CLAUDE_PROJECT_DIR="$AG283/answer" "$HOOKS/append-only-docs-edit.sh" >/dev/null 2>&1; echo $?)"
AG283_DOC="$SUITE_DIR/../docs/configuration.md"
written 'the configuration document gives the key' "$AG283_DOC" 'server_exceptions'
written 'and the order for using it' "$(prose "$AG283_DOC")" 'first update the installed plugin'

req AG-283.2
# Every server of such a list is named, so that excepting one does not pass the
# other.
ag283_repo two
ag283_file two a.txt "redis://\${REDIS_NODES:$AG283_P:6379,two${o}$AG283_IO:6379}"
ag283_config two "$(ag283_except "$AG283_P")"
ag283_run two
ag283_finds 'the other server of a list in a default, the first excepted' 'a.txt:1' 1
ag283_config two "$(ag283_except "$AG283_P" "two${o}$AG283_IO")"
ag283_run two
tok 'and excepting both passes the list' 'exit 0' "exit $AG283_ST"

# --- the workflow ------------------------------------------------------------

requirement AG-283.8 <<'REQ'
- text: `.github/workflows/server-check.yml` is a reusable workflow whose job
  and check are named `server-check`. It checks out the pull request's head
  commit, or the pushed commit, and agent-guards at the commit it was called
  at, with a read-only token, no credential left behind and no network, and its
  summary is the check's log. agent-guards calls it by path.
- from: AG-283
- kind: defect-permitting
- status: active
- direction: static: it reads the workflow files and runs the last step's
  script with a stand-in sudo
- note: What GitHub does with the file is not asked by any check here. The run
  on this repository's own pull requests is where that is seen.
REQ
shape_pin 'AG-283.8:static'
req AG-283.8

AG283_WF="$SUITE_DIR/../.github/workflows/server-check.yml"
AG283_CALLER="$SUITE_DIR/../.github/workflows/config.yml"
written 'the job is named server-check' "$AG283_WF" '    name: server-check'
written 'it is called, not run on its own' "$AG283_WF" '  workflow_call:'
written 'it reads the head commit of a pull request, not the merge' "$AG283_WF" \
  'ref: ${{ github.event.pull_request.head.sha || github.sha }}'
written 'and hands the check that commit' "$AG283_WF" \
  'COMMIT: ${{ github.event.pull_request.head.sha || github.sha }}'
written 'the token is read-only' "$AG283_WF" 'contents: read'
tok 'both checkouts leave no credential' '2' "$(grep -c 'persist-credentials: false' "$AG283_WF")"
written 'agent-guards is checked out at the commit called' "$AG283_WF" 'ref: ${{ job.workflow_sha }}'
written 'agent-guards calls it by path' "$AG283_CALLER" \
  '    uses: ./.github/workflows/server-check.yml'

# The last step's script, run as the runner would, but for sudo, which here
# only runs what it is given.
AG283_STEP=$(awk '/^      - name: run the server check$/ { s = 1 }
                  s && /^        run: \|$/ { f = 1; next }
                  f && /^          / { print substr($0, 11); next }
                  f && !/^$/ { exit }
                  f' "$AG283_WF")
holds 'the step is taken out of the file' "$AG283_STEP" 'check-servers.sh'
holds 'the check runs with no network' "$AG283_STEP" 'sudo unshare --net --'
holds 'and no environment of the runner' "$AG283_STEP" 'env -i'
rm -rf -- "$AG283/runner"
mkdir -p "$AG283/runner/bin" "$AG283/runner/work" "$AG283/runner/temp"
printf '#!/bin/bash\nwhile [ "$#" -gt 0 ] && [ "$1" != env ]; do shift; done\nexec "$@"\n' > "$AG283/runner/bin/sudo"
chmod +x "$AG283/runner/bin/sudo"
mkdir -p "$AG283/runner/work/agent-guards"
ln -s "$HOOKS" "$AG283/runner/work/agent-guards/hooks"
ag283_step() {  # ag283_step <repository> -- AG283_OUT, AG283_ERR, AG283_ST and AG283_SUMMARY
  rm -f "$AG283/runner/work/repo" "$AG283/runner/summary"
  ln -s "$AG283/$1" "$AG283/runner/work/repo"
  AG283_OUT=$(cd "$AG283/runner/work" && COMMIT=$(ag283_git "$1" rev-parse HEAD) \
    RUNNER_TEMP="$AG283/runner/temp" GITHUB_STEP_SUMMARY="$AG283/runner/summary" \
    PATH="$AG283/runner/bin:$PATH" bash -eo pipefail -c "$AG283_STEP" 2>"$AG283/err"); AG283_ST=$?
  AG283_ERR=$(< "$AG283/err")
  AG283_SUMMARY=$(cat -- "$AG283/runner/summary" 2>/dev/null)
}
ag283_step traced
tok 'the step fails as the check does' 'exit 1' "exit $AG283_ST"
holds 'its summary is the log' "$AG283_SUMMARY" 'found  a.txt:1  rule 2:'
lacks 'the summary does not show the name' "$AG283_SUMMARY" "$AG283_NEON_ID"
ag283_leak 'the workflow step' "$AG283_NEON"
ag283_step clean
tok 'and passes as it does' 'exit 0' "exit $AG283_ST"

# --- opting in ---------------------------------------------------------------

requirement AG-283.9 <<'REQ'
- text: The `guards.yml` `opt-in.sh` writes calls config-check.yml as job
  `agent-guards` and server-check.yml as job `agent-guards-servers`, both
  pinned to the release. It changes no existing workflow: when no workflow that
  git would commit calls server-check.yml, it says so and shows the job to add.
  Its closing advice names the new check for main's ruleset.
- from: AG-283
- kind: defect-permitting
- status: active
- direction: static: it drives opt-in.sh in fixture repositories with a
  stand-in claude and reads the files it leaves
REQ
shape_pin 'AG-283.9:static'
req AG-283.9

AG283_PIN=$(sed -n 's/^AG_VERSION=\(.*\)$/\1/p' "$HOOKS/tools/opt-in.sh")
AG283_USES="uses: bgunyel/agent-guards/.github/workflows/server-check.yml@agent-guards--v$AG283_PIN"
AG283_NOTICE='opt-in: no workflow here calls server-check.yml'
ag250_repo ag283-fresh
AG283_OUT=$(ag250_run ag283-fresh)
tok 'a new repository gets both jobs' \
  "  agent-guards:|    uses: bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v$AG283_PIN|  agent-guards-servers:|    $AG283_USES" \
  "$(sed -n '/^jobs:$/,$p' "$AG250/ag283-fresh/.github/workflows/guards.yml" | sed 1d | paste -sd '|' -)"
lacks 'and nothing is said to be missing' "$AG283_OUT" "$AG283_NOTICE"
holds 'the advice names the new check for the ruleset' "$AG283_OUT" 'agent-guards-servers / server-check'
AG283_BEFORE=$(ag250_tree ag283-fresh)
AG283_OUT=$(ag250_run ag283-fresh)
tok 'a second run changes nothing' "$AG283_BEFORE" "$(ag250_tree ag283-fresh)"

ag283_old() {  # ag283_old <name> <path> <line>... -- a repository holding this workflow
  local f="$AG250/$1/$2"
  ag250_repo "$1"
  mkdir -p "${f%/*}"
  shift 2
  printf '%s\n' "$@" > "$f"
}
AG283_OLD=('jobs:' '  agent-guards:' \
  '    uses: bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v0.2.0')
ag283_old ag283-old "$AG250_WF" "${AG283_OLD[@]}"
AG283_BEFORE=$(cksum < "$AG250/ag283-old/$AG250_WF")
AG283_OUT=$(ag250_run ag283-old)
tok 'an existing workflow is not changed' "$AG283_BEFORE" "$(cksum < "$AG250/ag283-old/$AG250_WF")"
holds 'it says that nothing calls the new check' "$AG283_OUT" "$AG283_NOTICE"
holds 'and shows the job to add' "$AG283_OUT" "  agent-guards-servers:"$'\n'"    $AG283_USES"
ag283_old ag283-has "$AG250_WF" "${AG283_OLD[@]}" '  servers:' "    $AG283_USES"
lacks 'a guards.yml that calls it is told nothing' "$(ag250_run ag283-has)" "$AG283_NOTICE"
ag283_old ag283-other .github/workflows/ci.yaml 'jobs:' '  s:' "    $AG283_USES"
lacks 'nor where another workflow calls it' "$(ag250_run ag283-other)" "$AG283_NOTICE"
ag283_old ag283-comment "$AG250_WF" "${AG283_OLD[@]}" "#   $AG283_USES"
holds 'a commented-out call is none' "$(ag250_run ag283-comment)" "$AG283_NOTICE"
ag283_old ag283-ignored "$AG250_WF" "${AG283_OLD[@]}"
printf '%s\n' 'jobs:' '  s:' "    $AG283_USES" > "$AG250/ag283-ignored/.github/workflows/local.yml"
printf '.github/workflows/local.yml\n' > "$AG250/ag283-ignored/.gitignore"
holds 'nor is one in a workflow git ignores' "$(ag250_run ag283-ignored)" "$AG283_NOTICE"

tok 'every fixture was built' '' "$AG283_BROKEN"
sourced_to_end
