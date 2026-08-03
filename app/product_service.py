# единственное место, где происходит импорт из OpenFoodFacts.

from app.database import db
from app.models import Product, Manufacturer
from app.open_food_facts import get_product_from_off


def get_product_name(off_product):
    """
    Get product name from OpenFoodFacts.
    Priority:
    1. English
    2. German
    3. French
    4. Other languages
    5. Generic names
    """

    name_fields = [
        "product_name_en",
        "product_name_de",
        "product_name_fr",
        "product_name_it",
        "product_name_es",
        "product_name_pt",
        "product_name_nl",
        "product_name_pl",
        "product_name_ru",
        "product_name_uk",
        "product_name_cs",
        "product_name_sk",
        "product_name_sv",
        "product_name_da",
        "product_name_fi",
        "product_name_no",
        "product_name_el",
        "product_name_tr",
        "product_name_ar",
        "product_name_he",
        "product_name_ja",
        "product_name_ko",
        "product_name_zh",
        "product_name_hi",

        "product_name",

        "generic_name",
        "generic_name_en",
        "generic_name_de",
        "generic_name_fr",
        "generic_name_it",
        "generic_name_es",
        "generic_name_pt",
        "generic_name_nl",
        "generic_name_pl",
        "generic_name_ru",
        "generic_name_uk",
    ]

    for field in name_fields:
        name = off_product.get(field)

        if isinstance(name, str) and name.strip():
            return name.strip()

    # fallback: any available product_name_xx
    for key, value in off_product.items():
        if key.startswith("product_name_"):
            if isinstance(value, str) and value.strip():
                return value.strip()

    return None


def import_product_from_off(barcode):

    # 1. Get product from OpenFoodFacts
    off_product = get_product_from_off(barcode)

    if not off_product:
        return None


    # 2. Check if product already exists locally

    product = Product.query.filter_by(
        bar_code=barcode
    ).first()

    if product:
        return product


    # 3. Create manufacturer

    brand = off_product.get("brands")

    manufacturer = None

    if brand:

        manufacturer = Manufacturer.query.filter_by(
            manufacturer_name=brand
        ).first()

        if not manufacturer:

            manufacturer = Manufacturer(
                manufacturer_name=brand
            )

            db.session.add(manufacturer)
            db.session.flush()


    # 4. Prepare product fields

    product_name = get_product_name(off_product)

    if not product_name:
        return None


    labels = off_product.get("labels_tags") or []
    categories = off_product.get("categories_tags") or []


    # 5. Create product

    product = Product(
        product_name=product_name,
        bar_code=barcode,

        volume=off_product.get(
            "quantity"
        ),

        prod_made_of=off_product.get(
            "ingredients_text"
        ),

        product_label=",".join(labels),

        cat_name=",".join(categories),

        manufacturer=manufacturer,

        product_emissions=0
    )


    try:
        db.session.add(product)
        db.session.commit()

    except Exception:
        db.session.rollback()
        raise


    return product