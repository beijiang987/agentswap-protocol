/**
 * 日志级别
 */
export declare enum LogLevel {
    DEBUG = 0,
    INFO = 1,
    WARN = 2,
    ERROR = 3
}
/**
 * Logger 配置
 */
interface LoggerConfig {
    level: LogLevel;
    prefix: string;
}
/**
 * 简单的日志工具
 */
export declare class Logger {
    private config;
    constructor(config?: Partial<LoggerConfig>);
    private formatTimestamp;
    private formatMessage;
    debug(message: string, data?: unknown): void;
    info(message: string, data?: unknown): void;
    warn(message: string, data?: unknown): void;
    error(message: string, data?: unknown): void;
    success(message: string, data?: unknown): void;
}
/**
 * 默认 logger 实例
 */
export declare const logger: Logger;
export {};
