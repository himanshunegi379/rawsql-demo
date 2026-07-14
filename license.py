import sqlite3

def get_user_by_id(user_id):
    # 1. Matches sqlite3.connect check
    conn = sqlite3.connect("users.db")
    cursor = conn.cursor()
    
    # 2. Matches cursor.execute with SELECT WHERE check (simple query)
    cursor.execute("SELECT * FROM users WHERE id = %s", (user_id,))
    
    # 3. Matches cursor.fetchone check
    user = cursor.fetchone()
    
    cursor.close()
    conn.close()
    return user

def get_all_active_products():
    conn = sqlite3.connect("store.db")
    cursor = conn.cursor()
    
    # 4. Matches SELECT ALL check (simple query)
    cursor.execute("SELECT * FROM products")
    
    # 5. Matches cursor.fetchall check
    products = cursor.fetchall()
    
    cursor.close()
    conn.close()
    return products

def add_new_order(order_data):
    # 6. Matches try/except review flag check (marks it as complex/needs review)
    try:
        conn = sqlite3.connect("store.db")
        cursor = conn.cursor()
        
        cursor.execute(
            "INSERT INTO orders (product_id, quantity, price) VALUES (%s, %s, %s)",
            (order_data['product_id'], order_data['quantity'], order_data['price'])
        )
        conn.commit()
    except Exception as e:
        print(f"Failed to add order: {e}")
