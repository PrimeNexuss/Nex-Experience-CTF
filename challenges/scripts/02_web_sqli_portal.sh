#!/usr/bin/env bash
set -euo pipefail

# Challenge: intentionally vulnerable SQLi login portal (for CTF/lab use only).

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y php libapache2-mod-php php-sqlite3 sqlite3

mkdir -p /var/www/html/portal

cat > /var/www/html/portal/index.php << 'PHP'
<?php
$db = new SQLite3('/var/www/html/portal/portal.db');

$message = "";
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $username = $_POST['username'] ?? '';
    $password = $_POST['password'] ?? '';

    // Basic WAF-like filtering to obfuscate the vulnerability
    $blocked_patterns = ['union', 'select', 'drop', 'delete', 'insert', 'update', '--', '#'];
    $username_lower = strtolower($username);
    $password_lower = strtolower($password);
    
    foreach ($blocked_patterns as $pattern) {
        if (strpos($username_lower, $pattern) !== false || strpos($password_lower, $pattern) !== false) {
            $message = "Security violation detected";
            goto render_page;
        }
    }

    // Intentionally vulnerable query with obfuscation
    // Case-sensitive filtering bypass possible
    $query = "SELECT username, role FROM users WHERE username='$username' AND password='$password'";
    
    try {
        $res = $db->query($query);
        if ($res && ($row = $res->fetchArray(SQLITE3_ASSOC))) {
            $message = "Welcome {$row['username']} ({$row['role']})";
        } else {
            $message = "Invalid credentials";
        }
    } catch (Exception $e) {
        $message = "System error - please try again";
    }
}

render_page:
?>
<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>Nex Portal</title>
  <style>
    body { font-family: sans-serif; margin: 2rem; background: #111; color: #eee; }
    .box { max-width: 420px; padding: 1rem; border: 1px solid #333; background: #1b1b1b; }
    input { width: 100%; margin: .4rem 0; padding: .5rem; background: #222; color: #eee; border: 1px solid #444; }
    button { padding: .5rem .8rem; background: #0b8f5a; color: #fff; border: 0; cursor: pointer; }
    .msg { margin-top: .8rem; color: #e8d27a; }
  </style>
</head>
<body>
  <h1>Nex-Experience Portal</h1>
  <p>Internal auth gateway (training target).</p>
  <div class="box">
    <form method="post">
      <label>Username</label>
      <input name="username" />
      <label>Password</label>
      <input type="password" name="password" />
      <button type="submit">Login</button>
    </form>
    <?php if ($message): ?>
      <div class="msg"><?php echo $message; ?></div>
    <?php endif; ?>
  </div>
  <p>Hint file: <code>/var/www/html/portal/notes.txt</code></p>
</body>
</html>
PHP

sqlite3 /var/www/html/portal/portal.db << 'SQL'
CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  username TEXT NOT NULL,
  password TEXT NOT NULL,
  role TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS secrets (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  flag TEXT NOT NULL,
  access_level TEXT NOT NULL
);

DELETE FROM users;
DELETE FROM secrets;

INSERT INTO users (username, password, role) VALUES ('admin', 'A1m0stSecure!', 'administrator');
INSERT INTO users (username, password, role) VALUES ('dev', 'dev123', 'developer');
INSERT INTO users (username, password, role) VALUES ('guest', 'guest123', 'visitor');

INSERT INTO secrets (flag, access_level) VALUES ('flag{nex_web_gateway_breached}', 'admin');
INSERT INTO secrets (flag, access_level) VALUES ('hint: check local users for sudo rights', 'developer');
SQL

# Hidden clues - better obfuscation
mkdir -p /var/www/html/portal/.backup
mkdir -p /var/www/html/portal/.cache
mkdir -p /var/www/html/portal/.logs

# Obfuscated hint in backup directory
cat > /var/www/html/portal/.backup/old_config.php.bak << 'EOF'
<?php
// DEPRECATED: Old auth implementation - DO NOT USE
// Security note: This version has SQL injection vulnerabilities
// Migration completed: 2024-03-15
// TODO: Remove after testing phase
/*
$query = "SELECT * FROM users WHERE username='\$username' AND password='\$password'";
if (strpos(\$query, 'UNION') !== false) {
    die("SQL injection detected");
}
*/
?>
EOF

# Hidden development notes
cat > /var/www/html/portal/.cache/dev_notes.tmp << 'EOF'
Portal development notes:
- Query structure: SELECT username, role FROM users WHERE username='' AND password=''
- Database contains secrets table with flag data
- WAF filters common SQL keywords but case-sensitive bypass possible
- Try alternative comment syntax: /**/
EOF

# System logs with subtle hints
cat > /var/www/html/portal/.logs/access.log << 'EOF'
2024-03-15 10:23:45 - Login attempt: admin - failed
2024-03-15 10:24:12 - Login attempt: dev - success
2024-03-15 10:25:03 - SQL injection attempt blocked - user: test' OR '1'='1
2024-03-15 10:26:17 - Security alert: multiple failed auth attempts
2024-03-15 10:27:44 - Note: Check /etc/passwd for unusual accounts after web compromise
EOF

# Remove obvious hints and make discovery harder
rm -f /var/www/html/portal/notes.txt
rm -f /home/devhint.txt

# Web flag hidden in database - requires SQL injection to extract
# The flag is now in the secrets table, not in files

chown -R www-data:www-data /var/www/html/portal
chmod 640 /var/www/html/portal/portal.db
chmod 644 /var/www/html/portal/index.php
chmod 644 /var/www/html/portal/.backup/old_config.php.bak
chmod 644 /var/www/html/portal/.cache/dev_notes.tmp
chmod 644 /var/www/html/portal/.logs/access.log

a2enmod php8.2 >/dev/null 2>&1 || true
systemctl restart apache2 || true

