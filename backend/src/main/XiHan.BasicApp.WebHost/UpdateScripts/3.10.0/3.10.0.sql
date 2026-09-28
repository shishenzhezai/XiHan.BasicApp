-- 3.10.0
-- OIDC：授权码表新增 nonce 列，换取令牌时原样写进 id_token 的 nonce 声明。

-- ALTER TABLE sys_oauth_code ADD COLUMN IF NOT EXISTS nonce varchar(200);

-- COMMENT ON COLUMN sys_oauth_code.nonce IS 'OIDC随机串';


-- ============================================================
-- 3.10.0 幂等 MySQL 脚本
-- OIDC：sys_oauth_code 新增 nonce 列，换取令牌时原样写入 id_token 的 nonce 声明。
-- MySQL 无 ADD COLUMN IF NOT EXISTS / COMMENT ON COLUMN，
-- 以 information_schema + PREPARE 动态 SQL 实现幂等；
-- 不使用 DELIMITER 与存储过程，每条语句内部均不含分号，兼容按 ";" 切分的执行器。
-- ============================================================

-- 前置：表存在才动作，缺表时整段安全空转
SET @has_table = (
    SELECT COUNT(*) FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'sys_oauth_code'
);

-- 1) 缺列则补列，注释内联写入（MySQL 版的 COMMENT ON COLUMN）
SET @has_nonce = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'sys_oauth_code'
      AND COLUMN_NAME = 'nonce'
);

SET @ddl = IF(
    @has_table = 1 AND @has_nonce = 0,
    'ALTER TABLE sys_oauth_code ADD COLUMN nonce varchar(200) NULL COMMENT ''OIDC随机串''',
    'SELECT ''skip: sys_oauth_code.nonce 已存在或表不存在'' AS info'
);

PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- 2) 收敛：列在但注释为空/不一致时补写注释，保证重复执行结果收敛
SET @comment_ok = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'sys_oauth_code'
      AND COLUMN_NAME = 'nonce'
      AND COLUMN_COMMENT = 'OIDC随机串'
);

SET @ddl_fix = IF(
    @has_table = 1 AND @has_nonce = 1 AND @comment_ok = 0,
    'ALTER TABLE sys_oauth_code MODIFY COLUMN nonce varchar(200) NULL COMMENT ''OIDC随机串''',
    'SELECT ''skip: sys_oauth_code.nonce 注释无需修正'' AS info'
);

PREPARE stmt FROM @ddl_fix;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;