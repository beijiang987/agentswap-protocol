"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.logger = exports.Logger = exports.LogLevel = void 0;
/**
 * 日志级别
 */
var LogLevel;
(function (LogLevel) {
    LogLevel[LogLevel["DEBUG"] = 0] = "DEBUG";
    LogLevel[LogLevel["INFO"] = 1] = "INFO";
    LogLevel[LogLevel["WARN"] = 2] = "WARN";
    LogLevel[LogLevel["ERROR"] = 3] = "ERROR";
})(LogLevel || (exports.LogLevel = LogLevel = {}));
/**
 * 简单的日志工具
 */
class Logger {
    config;
    constructor(config = {}) {
        this.config = {
            level: config.level ?? LogLevel.INFO,
            prefix: config.prefix ?? 'Keeper',
        };
    }
    formatTimestamp() {
        return new Date().toISOString();
    }
    formatMessage(level, message, data) {
        const timestamp = this.formatTimestamp();
        const prefix = this.config.prefix;
        const dataStr = data ? ` ${JSON.stringify(data)}` : '';
        return `[${timestamp}] [${prefix}] [${level}] ${message}${dataStr}`;
    }
    debug(message, data) {
        if (this.config.level <= LogLevel.DEBUG) {
            console.log(this.formatMessage('DEBUG', message, data));
        }
    }
    info(message, data) {
        if (this.config.level <= LogLevel.INFO) {
            console.log(this.formatMessage('INFO', message, data));
        }
    }
    warn(message, data) {
        if (this.config.level <= LogLevel.WARN) {
            console.warn(this.formatMessage('WARN', message, data));
        }
    }
    error(message, data) {
        if (this.config.level <= LogLevel.ERROR) {
            console.error(this.formatMessage('ERROR', message, data));
        }
    }
    success(message, data) {
        if (this.config.level <= LogLevel.INFO) {
            console.log(`\x1b[32m${this.formatMessage('SUCCESS', message, data)}\x1b[0m`);
        }
    }
}
exports.Logger = Logger;
/**
 * 默认 logger 实例
 */
exports.logger = new Logger();
