/**
 * Database configuration for EcoBasket application (Node.js)
 * Supports SQLite (development) and PostgreSQL (production)
 */

const path = require('path');

const DATABASE_CONFIG = {
  development: {
    type: 'sqlite',
    storage: path.join(__dirname, '..', 'data', 'ecobasket.db'),
    logging: console.log
  },
  production: {
    type: 'postgresql',
    host: process.env.DB_HOST || 'localhost',
    port: parseInt(process.env.DB_PORT || '5432'),
    database: process.env.DB_NAME || 'ecobasket',
    username: process.env.DB_USER || 'postgres',
    password: process.env.DB_PASSWORD || '',
    logging: false
  },
  test: {
    type: 'sqlite',
    storage: ':memory:',
    logging: false
  }
};

function getConfig(environment = 'development') {
  return DATABASE_CONFIG[environment] || DATABASE_CONFIG.development;
}

function getDatabaseUrl(environment = 'development') {
  const config = getConfig(environment);
  
  if (config.type === 'sqlite') {
    return `sqlite:${config.storage}`;
  } else if (config.type === 'postgresql') {
    return `postgresql://${config.username}:${config.password}@${config.host}:${config.port}/${config.database}`;
  } else {
    throw new Error(`Unsupported database type: ${config.type}`);
  }
}

module.exports = {
  DATABASE_CONFIG,
  getConfig,
  getDatabaseUrl
};




