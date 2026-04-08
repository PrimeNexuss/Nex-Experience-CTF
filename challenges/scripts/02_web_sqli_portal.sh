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

    // Intentionally vulnerable query for CTF purposes.
    $query = "SELECT username, role FROM users WHERE username='$username' AND password='$password'";
    $res = $db->query($query);

    if ($res && ($row = $res->fetchArray(SQLITE3_ASSOC))) {
        $message = "Welcome {$row['username']} ({$row['role']})";
    } else {
        $message = "Invalid credentials";
    }
}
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
DELETE FROM users;
INSERT INTO users (username, password, role) VALUES ('admin', 'A1m0stSecure!', 'administrator');
INSERT INTO users (username, password, role) VALUES ('dev', 'dev123', 'developer');
SQL

cat > /var/www/html/portal/notes.txt << 'EOF'
Nex-Experience internal note:
- Old login code still in use.
- If auth fails, inspect query behavior.
EOF

# Companion web flag + privesc breadcrumb chain
mkdir -p /var/www/html/portal/.secrets
cat > /var/www/html/portal/.secrets/web_flag.txt << 'EOF'
flag{nex_web_gateway_breached}
EOF

cat > /var/www/html/portal/.secrets/next_step.txt << 'EOF'
Nice work.
Pivot idea:
- Check local users for maintenance accounts.
- One account has a very permissive sudo editor rule.
EOF

# Easy-to-find clue for first foothold users
cat > /home/devhint.txt << 'EOF'
Nex-Experience hint:
- Web foothold is only phase 1.
- Try enumerating sudo rights for local users.
EOF

chown -R www-data:www-data /var/www/html/portal
chmod 640 /var/www/html/portal/portal.db
chmod 644 /var/www/html/portal/index.php /var/www/html/portal/notes.txt
chmod 644 /var/www/html/portal/.secrets/web_flag.txt /var/www/html/portal/.secrets/next_step.txt
chmod 644 /home/devhint.txt

a2enmod php8.2 >/dev/null 2>&1 || true
systemctl restart apache2 || true

