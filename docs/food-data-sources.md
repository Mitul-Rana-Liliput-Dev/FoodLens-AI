# Food data sources

FoodLens stores source provenance separately from food and nutrient records.
Every nutrient value is expressed per 100 g edible portion and may be `NULL`
when the source does not report it. Missing values are not interpreted as zero.

Preferred sources are appropriately licensed Bangladesh food-composition
publications and USDA FoodData Central. The backend USDA client requires
`USDA_API_KEY`, preserves the USDA `fdcId`, and never exposes the key to mobile
or browser clients. Before importing a source, record its license, reference
URL, publication/retrieval date, and permitted usage in `food_data_sources`.

No production nutrient records are seeded by Phase 3 because unverified values
must not be invented.
