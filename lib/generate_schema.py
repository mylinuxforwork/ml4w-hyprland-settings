import requests
from bs4 import BeautifulSoup
import json
import re

WIKI_URL = "https://wiki.hypr.land/Configuring/Variables/"

def fetch_and_parse():
    print(f"Fetching {WIKI_URL}...")
    response = requests.get(WIKI_URL)
    
    if response.status_code != 200:
        print(f"Failed to fetch page. Status code: {response.status_code}")
        return None

    soup = BeautifulSoup(response.text, 'html.parser')
    schema = {}

    # The wiki typically uses h2 or h3 for section headers (categories)
    # and standard HTML tables for the variables.
    headers = soup.find_all(['h2', 'h3'])

    for header in headers:
        category_name = header.get_text().strip().lower()
        
        # Skip generic headers that aren't configuration categories
        if category_name in ["contents", "variable types", "custom text variables"]:
            continue

        # Find the next table that follows this header
        # We look at the next siblings until we hit another header or a table
        next_node = header.find_next_sibling()
        table = None
        
        while next_node and next_node.name not in ['h2', 'h3']:
            if next_node.name == 'table':
                table = next_node
                break
            next_node = next_node.find_next_sibling()

        if table:
            variables = {}
            rows = table.find('tbody').find_all('tr') if table.find('tbody') else table.find_all('tr')
            
            for row in rows:
                cols = row.find_all('td')
                if len(cols) >= 3:
                    # Column map (usually): Name | Description | Type | Default
                    var_name = cols[0].get_text().strip()
                    var_type = cols[2].get_text().strip().lower()
                    
                    # Clean up types (sometimes they have extra text or brackets)
                    # Maps types to our standardized internal types
                    standard_type = "str"
                    if "int" in var_type: standard_type = "int"
                    elif "float" in var_type: standard_type = "float"
                    elif "bool" in var_type: standard_type = "bool"
                    elif "color" in var_type: standard_type = "str" # Colors are technically strings
                    
                    # Ensure we don't grab garbage rows
                    if var_name and var_name != "name":
                        variables[var_name] = {
                            "type": standard_type,
                            "raw_type": var_type
                        }
            
            if variables:
                schema[category_name] = variables
                print(f"Found {len(variables)} variables in category: '{category_name}'")

    return schema

if __name__ == "__main__":
    schema_data = fetch_and_parse()
    
    if schema_data:
        output_file = "hyprland_schema.json"
        with open(output_file, "w") as f:
            json.dump(schema_data, f, indent=4)
        print(f"\nSuccess! Schema saved to {output_file}")