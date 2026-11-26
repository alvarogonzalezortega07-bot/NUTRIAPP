"""Exporta TODA la base USDA SR Legacy (abril 2018, CC0) con ~30 nutrientes
por alimento a assets/alimentos/base_completa.json (formato compacto).
Un nutriente sin dato queda como null (nunca 0)."""
import csv, io, json, sys, urllib.request, zipfile

URL = "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_csv_2018-04.zip"
# (nutrient_nbr, clave, decimales)
NUT = [
    (208, "kcal", 0), (203, "proteina_g", 2), (204, "grasa_g", 2), (205, "carbohidratos_g", 2),
    (291, "fibra_g", 1), (269, "azucares_g", 2), (606, "grasa_saturada_g", 2),
    (645, "grasa_monoinsaturada_g", 2), (646, "grasa_poliinsaturada_g", 2), (601, "colesterol_mg", 0),
    (255, "agua_g", 1), (307, "sodio_mg", 0), (306, "potasio_mg", 0), (301, "calcio_mg", 0),
    (303, "hierro_mg", 2), (304, "magnesio_mg", 0), (305, "fosforo_mg", 0), (309, "zinc_mg", 2),
    (320, "vitamina_a_ug", 0), (401, "vitamina_c_mg", 1), (328, "vitamina_d_ug", 1),
    (323, "vitamina_e_mg", 2), (430, "vitamina_k_ug", 1), (404, "tiamina_mg", 3),
    (405, "riboflavina_mg", 3), (406, "niacina_mg", 2), (415, "vitamina_b6_mg", 3),
    (417, "folato_ug", 0), (418, "vitamina_b12_ug", 2),
]
CATEGORIAS_ES = {
    "Dairy and Egg Products": "Lácteos y huevos", "Spices and Herbs": "Especias y hierbas",
    "Baby Foods": "Alimentos infantiles", "Fats and Oils": "Grasas y aceites",
    "Poultry Products": "Aves", "Soups, Sauces, and Gravies": "Sopas y salsas",
    "Sausages and Luncheon Meats": "Embutidos y fiambres", "Breakfast Cereals": "Cereales de desayuno",
    "Fruits and Fruit Juices": "Frutas y zumos", "Pork Products": "Cerdo",
    "Vegetables and Vegetable Products": "Verduras y hortalizas",
    "Nut and Seed Products": "Frutos secos y semillas", "Beef Products": "Vacuno",
    "Beverages": "Bebidas", "Finfish and Shellfish Products": "Pescados y mariscos",
    "Legumes and Legume Products": "Legumbres", "Lamb, Veal, and Game Products": "Cordero, ternera lechal y caza",
    "Baked Products": "Productos horneados", "Sweets": "Dulces", "Cereal Grains and Pasta": "Cereales y pasta",
    "Fast Foods": "Comida rápida", "Meals, Entrees, and Side Dishes": "Platos preparados",
    "Snacks": "Aperitivos", "American Indian/Alaska Native Foods": "Alimentos nativos de América",
    "Restaurant Foods": "Comida de restaurante",
    "Alcoholic Beverages": "Bebidas alcohólicas",
    "Branded Food Products Database": "Productos de marca",
}
EXCLUIR_CATEGORIAS = {"Quality Control Materials"}  # muestras de laboratorio

def leer(z, archivo):
    nombre = next(n for n in z.namelist() if n.split("/")[-1] == archivo)
    return csv.DictReader(io.TextIOWrapper(z.open(nombre), encoding="utf-8"))

def main(seleccion, salida, informe):
    z = zipfile.ZipFile(io.BytesIO(urllib.request.urlopen(URL, timeout=300).read()))
    pos = {nbr: i for i, (nbr, _, _) in enumerate(NUT)}
    dec = [d for _, _, d in NUT]
    nut_id = {}
    for f in leer(z, "nutrient.csv"):
        try:
            nbr = int(float(f["nutrient_nbr"]))
        except (TypeError, ValueError):
            continue
        if nbr in pos:
            nut_id[f["id"]] = pos[nbr]
    cats, sin_traducir, excluidas = {}, set(), set()
    for f in leer(z, "food_category.csv"):
        if f["description"] in EXCLUIR_CATEGORIAS:
            excluidas.add(f["id"])
            continue
        es = CATEGORIAS_ES.get(f["description"])
        if es is None:
            sin_traducir.add(f["description"])
        cats[f["id"]] = es or f["description"]
    alimentos = {}
    for f in leer(z, "food.csv"):
        alimentos[f["fdc_id"]] = [int(f["fdc_id"]), f["description"], f["food_category_id"], [None] * len(NUT)]
    for f in leer(z, "food_nutrient.csv"):
        a = alimentos.get(f["fdc_id"])
        i = nut_id.get(f["nutrient_id"])
        if a is not None and i is not None:
            v = round(float(f["amount"]), dec[i])
            a[3][i] = int(v) if dec[i] == 0 else v
    # Nombres en español verificados para los alimentos seleccionados.
    sel = json.load(open(seleccion, encoding="utf-8"))
    por_desc = {a[1]: a for a in alimentos.values()}
    nombres_es, frecuencias = {}, {}
    for s in sel:
        a = por_desc.get(s["usda"])
        if a:
            nombres_es[str(a[0])] = s["nombre"]
            frecuencias[str(a[0])] = s.get("frecuencia", 2)
    validos = [a for a in alimentos.values()
               if a[2] not in excluidas
               and None not in (a[3][0], a[3][1], a[3][2], a[3][3])]
    validos.sort(key=lambda a: a[1])
    usadas = sorted({a[2] for a in validos})
    resultado = {
        "fuente": "USDA FoodData Central, SR Legacy (abril 2018)",
        "licencia": "CC0 1.0 Universal (dominio público)",
        "url": URL,
        "nota": "Valores por 100 g de porción comestible. null = sin dato.",
        "nutrientes": [k for _, k, _ in NUT],
        "categorias": {c: cats.get(c, c) for c in usadas},
        "nombres_es": nombres_es,
        "frecuencias": frecuencias,
        "alimentos": validos,
    }
    texto = json.dumps(resultado, ensure_ascii=False, separators=(",", ":"))
    open(salida, "w", encoding="utf-8").write(texto)
    inf = [f"Alimentos totales: {len(alimentos)}", f"Con macronutrientes completos: {len(validos)}",
           f"Categorías: {len(usadas)}", f"Sin traducir: {sorted(sin_traducir)}",
           f"Nombres en español: {len(nombres_es)}", f"Tamaño: {len(texto.encode())} bytes"]
    cobertura = [sum(1 for a in validos if a[3][i] is not None) for i in range(len(NUT))]
    inf += [f"  {k}: {c}/{len(validos)}" for (_, k, _), c in zip(NUT, cobertura)]
    open(informe, "w", encoding="utf-8").write("\n".join(inf) + "\n")
    print("\n".join(inf))
    return 0

if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:4]))
