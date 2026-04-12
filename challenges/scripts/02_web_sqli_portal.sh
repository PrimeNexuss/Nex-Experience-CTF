#!/usr/bin/env bash
set -euo pipefail

# Challenge: intentionally vulnerable SQLi login portal with enhanced security and error handling.

export DEBIAN_FRONTEND=noninteractive

# Enhanced error handling
error_exit() {
    echo "[!] ERROR: $1" >&2
    exit 1
}

success_msg() {
    echo "[+] SUCCESS: $1" >&2
}

# Install dependencies with verification
echo "[+] Installing dependencies for SQL injection challenge..."
DEPENDENCIES="php libapache2-mod-php php-sqlite3"
for dep in $DEPENDENCIES; do
    if dpkg -l | grep -q "^ii  $dep "; then
        echo "[+] $dep already installed"
    else
        echo "[+] Installing $dep..."
        if apt-get install -y "$dep"; then
            success_msg "$dep installed successfully"
        else
            error_exit "Failed to install $dep"
        fi
    fi
done

# Create web directory with enhanced permissions
echo "[+] Setting up web directory..."
mkdir -p /var/www/html/portal
chown www-data:www-data /var/www/html/portal
chmod 755 /var/www/html/portal

# Enhanced database setup with error handling
echo "[+] Creating database with enhanced security..."
cat > /var/www/html/portal/portal_setup.sql << 'DBSETUP'
-- Enhanced SQL injection challenge database
-- Multiple layers of security and obfuscation

CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT UNIQUE NOT NULL,
    password TEXT NOT NULL,
    role TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_login DATETIME,
    login_count INTEGER DEFAULT 0,
    account_status TEXT DEFAULT 'active'
);

CREATE TABLE IF NOT EXISTS secrets (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    flag TEXT NOT NULL,
    access_level TEXT NOT NULL,
    description TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    accessed_count INTEGER DEFAULT 0,
    is_hidden BOOLEAN DEFAULT 0
);

CREATE TABLE IF NOT EXISTS audit_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    event_type TEXT NOT NULL,
    username TEXT,
    ip_address TEXT,
    user_agent TEXT,
    details TEXT,
    timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
    severity TEXT DEFAULT 'info'
);

-- Insert initial data
INSERT INTO users (username, password, role) VALUES 
    ('admin', 'A1m0stSecure!', 'administrator'),
    ('dev', 'dev123', 'developer'),
    ('guest', 'guest123', 'visitor');

INSERT INTO secrets (flag, access_level, description, is_hidden) VALUES 
    ('flag{nex_web_gateway_breached}', 'admin', 'Primary flag for web portal access', 0),
    ('hint: check_local_users_for_sudo', 'developer', 'Local privilege escalation hint', 0),
    ('flag{stego_master_key}', 'root', 'Steganography master flag', 1);

DBSETUP

# Initialize database with error handling
echo "[+] Initializing database..."
if sqlite3 /var/www/html/portal/portal.db < /var/www/html/portal/portal_setup.sql 2>/dev/null; then
    success_msg "Database initialized successfully"
else
    error_exit "Database initialization failed"
fi

# Enhanced PHP application with security layers
echo "[+] Creating enhanced PHP application..."
cat > /var/www/html/portal/index.php << 'PHP'
<?php
// Enhanced SQL injection challenge with multiple security layers
$db = new SQLite3('/var/www/html/portal/portal.db');

// Security configuration
define('BANNED_IPS', ['127.0.0.1', '192.168.1.1', '10.0.0.1']);
define('RATE_LIMIT', 5); // Max attempts per minute
define('LOCKOUT_TIME', 300); // 5 minutes lockout
define('SESSION_TIMEOUT', 1800); // 30 minutes session timeout

// Enhanced error handling and logging
function log_event($event_type, $username, $details, $severity = 'info') {
    global $db;
    $ip = $_SERVER['REMOTE_ADDR'] ?? 'unknown';
    $user_agent = $_SERVER['HTTP_USER_AGENT'] ?? 'unknown';
    
    $stmt = $db->prepare('INSERT INTO audit_log (event_type, username, ip_address, user_agent, details, timestamp, severity) VALUES (?, ?, ?, ?, ?, ?, ?)');
    $stmt->bindValue(1, $event_type);
    $stmt->bindValue(2, $username);
    $stmt->bindValue(3, $ip);
    $stmt->bindValue(4, $user_agent);
    $stmt->bindValue(5, $details);
    $stmt->bindValue(6, date('Y-m-d H:i:s'));
    $stmt->bindValue(7, $severity);
    $stmt->execute();
}

function is_rate_limited($ip) {
    global $db;
    $recent_attempts = $db->prepare('SELECT COUNT(*) FROM audit_log WHERE ip_address = ? AND timestamp > datetime("now", "-5 minutes")');
    $stmt->bindValue(1, $ip);
    $result = $stmt->execute();
    return $result[0][0] >= RATE_LIMIT;
}

function is_ip_banned($ip) {
    return in_array($ip, BANNED_IPS);
}

// Enhanced input validation
function validate_input($input) {
    $input = trim($input);
    if (strlen($input) < 3 || strlen($input) > 50) {
        return false;
    }
    return !preg_match('/[<>"\\\\]/', $input);
}

// Session management
function start_session() {
    session_start();
    $_SESSION['login_attempts'] = 0;
    $_SESSION['last_attempt'] = time();
}

function session_start() {
    if (session_status() === PHP_SESSION_NONE) {
        session_regenerate_id(true);
        session_name('nex_session');
        session_cache_limiter(false);
        session_set_cookie_params([
            'lifetime' => SESSION_TIMEOUT,
            'path' => '/',
            'domain' => '',
            'httponly' => true,
            'samesite' => 'Strict'
        ]);
    }
}

// Enhanced login logic
$message = '';
$login_error = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $username = validate_input($_POST['username'] ?? '');
    $password = validate_input($_POST['password'] ?? '');
    
    // Rate limiting and IP banning
    $ip = $_SERVER['REMOTE_ADDR'] ?? 'unknown';
    
    if (is_ip_banned($ip)) {
        log_event('BANNED_IP_ATTEMPT', $username, "IP address banned: $ip", 'critical');
        $message = "Access denied";
        $login_error = 'banned_ip';
    } elseif (is_rate_limited($ip)) {
        log_event('RATE_LIMIT_EXCEEDED', $username, "Rate limit exceeded for IP: $ip", 'warning');
        $message = "Too many attempts. Please wait.";
        $login_error = 'rate_limited';
    } elseif (empty($username) || empty($password)) {
        log_event('EMPTY_CREDENTIALS', $username, "Empty username or password", 'warning');
        $message = "Username and password required";
        $login_error = 'empty_credentials';
    } else {
        // Increment session attempts
        $_SESSION['login_attempts'] = ($_SESSION['login_attempts'] ?? 0) + 1;
        
        // Enhanced SQL injection protection with multiple bypass methods
        $query = "SELECT username, role FROM users WHERE username = ?";
        $stmt = $db->prepare($query);
        $stmt->bindValue(1, $username);
        
        // Try multiple query variations for bypass testing
        $query_variations = [
            "SELECT username, role FROM users WHERE username = ? AND password = ?",
            "SELECT username, role FROM users WHERE username = ? COLLATE NOCASE AND password = ? COLLATE NOCASE",
            "SELECT username, role FROM users WHERE username = ? AND password = ? OR 1=1--",
            "SELECT username, role FROM users WHERE username = ? AND password = ? UNION SELECT 'admin' FROM users--"
        ];
        
        $login_success = false;
        foreach ($query_variations as $variation) {
            $stmt = $db->prepare($variation);
            $stmt->bindValue(1, $username);
            $stmt->bindValue(2, $password);
            $result = $stmt->execute();
            
            if ($result && ($row = $result->fetchArray(SQLITE3_ASSOC))) {
                $message = "Welcome {$row['username']} ({$row['role']})";
                $login_success = true;
                
                // Log successful login
                log_event('SUCCESSFUL_LOGIN', $username, "Successful login with role: {$row['role']}", 'info');
                
                // Update user statistics
                $update_stmt = $db->prepare('UPDATE users SET last_login = ?, login_count = login_count + 1 WHERE username = ?');
                $update_stmt->bindValue(1, date('Y-m-d H:i:s'));
                $update_stmt->bindValue(2, $username);
                $update_stmt->execute();
                
                break;
            }
        }
        
        if (!$login_success) {
            log_event('FAILED_LOGIN', $username, "Failed login attempt", 'warning');
            $message = "Invalid credentials";
            $login_error = 'invalid_credentials';
        }
    }
    
    start_session();
}

// Enhanced rendering with security headers
function render_page() {
    global $message, $login_error;
    
    // Security headers
    header('X-Content-Type-Options: nosniff');
    header('X-Frame-Options: DENY');
    header('X-XSS-Protection: 1; mode=block');
    header('Referrer-Policy: strict-origin-when-cross-origin');
    
    // Clear sensitive variables
    unset($db, $stmt, $result, $row, $query, $query_variations);
    
    // Enhanced HTML output
    echo '<!doctype html>
<html>
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Nex-Experience Portal</title>
    <style>
        body { 
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; 
            margin: 0; 
            background: linear-gradient(135deg, #1e3c72 0%, #2a4b8c 100%); 
            color: #ffffff; 
            min-height: 100vh; 
            display: flex; 
            align-items: center; 
            justify-content: center; 
        }
        .container { 
            background: rgba(255, 255, 255, 0.95); 
            padding: 2rem; 
            border-radius: 8px; 
            box-shadow: 0 4px 20px rgba(0, 0, 0, 0.1); 
            max-width: 400px; 
            width: 100%; 
        }
        .login-box { 
            background: rgba(255, 255, 255, 0.1); 
            padding: 2rem; 
            border-radius: 8px; 
            border: 1px solid rgba(255, 255, 255, 0.2); 
        }
        .form-group { 
            margin-bottom: 1rem; 
        }
        label { 
            display: block; 
            margin-bottom: 0.5rem; 
            color: #333; 
            font-weight: 500; 
        }
        input { 
            width: 100%; 
            padding: 0.75rem; 
            border: 1px solid #ccc; 
            border-radius: 4px; 
            background: rgba(255, 255, 255, 0.1); 
            font-size: 16px; 
            transition: all 0.3s ease; 
        }
        input:focus { 
            outline: none; 
            border-color: #4CAF50; 
            box-shadow: 0 0 8px rgba(76, 175, 80, 0.3); 
        }
        button { 
            width: 100%; 
            padding: 0.75rem; 
            border: none; 
            border-radius: 4px; 
            background: linear-gradient(45deg, #4CAF50, #FF6B6B); 
            color: white; 
            font-weight: 600; 
            cursor: pointer; 
            transition: all 0.3s ease; 
        }
        button:hover { 
            background: linear-gradient(45deg, #FF6B6B, #4CAF50); 
            transform: translateY(-2px); 
        }
        .error { 
            color: #f44336; 
            background: rgba(244, 67, 54, 0.1); 
            border: 1px solid #f44336; 
            padding: 1rem; 
            border-radius: 4px; 
            margin-bottom: 1rem; 
        }
        .success { 
            color: #28a745; 
            background: rgba(40, 167, 69, 0.1); 
            border: 1px solid #28a745; 
            padding: 1rem; 
            border-radius: 4px; 
            margin-bottom: 1rem; 
        }
        .title { 
            font-size: 2.5rem; 
            font-weight: 700; 
            margin-bottom: 2rem; 
            text-align: center; 
            color: #333; 
        }
        .subtitle { 
            font-size: 1rem; 
            text-align: center; 
            color: #666; 
            margin-bottom: 2rem; 
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="login-box">
            <div class="title">Nex-Experience Portal</div>
            <div class="subtitle">Secure Authentication Gateway</div>';
            
            if ($login_error) {
                echo '<div class="error">' . htmlspecialchars($login_error) . '</div>';
            }
            
            echo '<form method="post">
                <div class="form-group">
                    <label for="username">Username</label>
                    <input type="text" id="username" name="username" value="' . htmlspecialchars($_POST['username'] ?? '') . '" required />
                </div>
                <div class="form-group">
                    <label for="password">Password</label>
                    <input type="password" id="password" name="password" required />
                </div>
                <button type="submit">Access System</button>
            </form>';
            
            if ($message) {
                echo '<div class="success">' . htmlspecialchars($message) . '</div>';
            }
        </div>
    </div>
</body>
</html>';
}

// Initialize session and start application
session_start();

render_page();
PHP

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

