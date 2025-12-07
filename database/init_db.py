#!/usr/bin/env python3
"""
Database initialization script for EcoBasket
Creates the database and tables from schema.sql
"""
import sqlite3
import sys
from pathlib import Path

def init_sqlite_database(db_path, schema_path):
    """Initialize SQLite database with schema"""
    # Create data directory if it doesn't exist
    db_path.parent.mkdir(parents=True, exist_ok=True)
    
    # Connect to database (creates file if it doesn't exist)
    conn = sqlite3.connect(str(db_path))
    cursor = conn.cursor()
    
    # Read and execute schema
    with open(schema_path, 'r') as f:
        schema = f.read()
    
    # Execute schema (split by semicolons for multiple statements)
    cursor.executescript(schema)
    
    conn.commit()
    conn.close()
    print(f"✓ Database initialized at {db_path}")

def main():
    """Main function"""
    base_dir = Path(__file__).parent.parent
    db_path = base_dir / 'data' / 'ecobasket.db'
    schema_path = Path(__file__).parent / 'schema.sql'
    
    if not schema_path.exists():
        print(f"Error: Schema file not found at {schema_path}")
        sys.exit(1)
    
    try:
        init_sqlite_database(db_path, schema_path)
        print("✓ Database setup complete!")
    except Exception as e:
        print(f"Error initializing database: {e}")
        sys.exit(1)

if __name__ == '__main__':
    main()




