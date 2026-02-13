/**
 * PM2 进程管理配置
 *
 * 使用方法：
 * 1. 安装 PM2: npm install -g pm2
 * 2. 启动: pm2 start ecosystem.config.js
 * 3. 查看日志: pm2 logs keeper-base
 * 4. 停止: pm2 stop all
 * 5. 重启: pm2 restart all
 */
module.exports = {
  apps: [
    {
      name: 'keeper-base',
      script: 'dist/index.js',
      instances: 1,
      autorestart: true,
      watch: false,
      max_memory_restart: '500M',
      env: {
        CHAIN: 'base-sepolia',
        NODE_ENV: 'production',
      },
      env_production: {
        CHAIN: 'base',
        NODE_ENV: 'production',
      },
    },
    {
      name: 'keeper-bsc',
      script: 'dist/index.js',
      instances: 1,
      autorestart: true,
      watch: false,
      max_memory_restart: '500M',
      env: {
        CHAIN: 'bsc-testnet',
        NODE_ENV: 'production',
      },
      env_production: {
        CHAIN: 'bsc',
        NODE_ENV: 'production',
      },
    },
  ],
};
