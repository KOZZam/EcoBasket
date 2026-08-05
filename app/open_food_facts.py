import requests

OFF_URL = "https://world.openfoodfacts.org/api/v2/product/"

HEADERS = {
    "User-Agent": "EcoBasket/1.0 (iseeanastasi@gmail.com)"
}


def get_product_from_off(barcode):
    url = f"{OFF_URL}{barcode}.json"

    response = requests.get(
        url,
        headers=HEADERS
    )

    print("STATUS CODE:", response.status_code)

    if response.status_code != 200:
        return None

    data = response.json()

    print("API RESPONSE STATUS:", data.get("status"))

    if data.get("status") != 1:
        return None

    product = data["product"]

    print("\n===== AVAILABLE OFF FIELDS =====")

    for key in sorted(product.keys()):
        print(f"{key}: {product[key]}")

    print("===== END =====\n")

    return product