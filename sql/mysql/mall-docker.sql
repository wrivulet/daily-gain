-- 会员、支付、商城原始脚本导入后的 Docker 本地体验配置。
-- 支付通知在 Compose 网络内回调本服务；正式部署请通过管理后台配置实际业务回调地址。
UPDATE `pay_app`
SET `order_notify_url` = REPLACE(`order_notify_url`, 'http://127.0.0.1:48080', 'http://yudao-server:48080'),
    `refund_notify_url` = REPLACE(`refund_notify_url`, 'http://127.0.0.1:48080', 'http://yudao-server:48080'),
    `transfer_notify_url` = REPLACE(`transfer_notify_url`, 'http://127.0.0.1:48080', 'http://yudao-server:48080')
WHERE `tenant_id` = 1 AND `app_key` IN ('mall', 'wallet', 'demo');

-- 原始数据中的真实渠道包含演示参数，本地体验仅保留模拟支付和余额支付。
UPDATE `pay_channel`
SET `status` = 1
WHERE `tenant_id` = 1 AND `code` NOT IN ('mock', 'wallet');
