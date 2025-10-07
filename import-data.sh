#!/bin/bash

# Configuration
MONGO_USER="${MONGO_ADMIN_USER:-admin}"
MONGO_PASS="${MONGO_ADMIN_PASSWD:-secret123}"
MONGO_HOST="localhost:27016"
DATABASE_NAME="${DB_NAME:-PAYGO_DB}"
DATA_DIR="./data"  # Dossier contenant vos fichiers .bson

# Couleurs pour l'affichage
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${BLUE}═══════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}   📦 Import de données BSON dans MongoDB${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════${NC}"
echo ""

# Vérifier que le dossier data existe
if [ ! -d "$DATA_DIR" ]; then
    echo -e "${RED}❌ Le dossier '$DATA_DIR' n'existe pas!${NC}"
    echo -e "${YELLOW}Veuillez placer vos fichiers .bson dans ce dossier.${NC}"
    exit 1
fi

# Compter les fichiers .bson
BSON_COUNT=$(find "$DATA_DIR" -name "*.bson" | wc -l)
if [ "$BSON_COUNT" -eq 0 ]; then
    echo -e "${RED}❌ Aucun fichier .bson trouvé dans '$DATA_DIR'${NC}"
    exit 1
fi

echo -e "${GREEN}✅ $BSON_COUNT fichiers .bson trouvés${NC}"
echo ""

# Vérifier que MongoDB est accessible
echo -e "${BLUE}🔍 Vérification de la connexion MongoDB...${NC}"
docker exec mongo_rs0 mongosh \
    "mongodb://$MONGO_USER:$MONGO_PASS@mongo1:27017,mongo2:27017,mongo3:27017/?replicaSet=rs0&authSource=admin" \
    --eval "db.adminCommand('ping')" > /dev/null 2>&1

if [ $? -ne 0 ]; then
    echo -e "${RED}❌ Impossible de se connecter à MongoDB${NC}"
    echo -e "${YELLOW}Vérifiez que les conteneurs sont démarrés avec: docker-compose ps${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Connexion MongoDB OK${NC}"
echo ""

# Fonction pour extraire le nom de collection du nom de fichier
get_collection_name() {
    local filename=$(basename "$1")
    # Supprimer l'extension .bson
    echo "${filename%.bson}"
}

# Importer chaque fichier .bson
echo -e "${BLUE}📥 Début de l'importation...${NC}"
echo ""

SUCCESS_COUNT=0
FAILED_COUNT=0

for bson_file in "$DATA_DIR"/*.bson; do
    if [ -f "$bson_file" ]; then
        COLLECTION_NAME=$(get_collection_name "$bson_file")

        echo -e "${YELLOW}⏳ Import de: $COLLECTION_NAME${NC}"

        # Copier le fichier dans le conteneur
        docker cp "$bson_file" mongo_rs0:/tmp/

        # Utiliser mongorestore pour importer
        docker exec mongo_rs0 mongorestore \
            --uri="mongodb://$MONGO_USER:$MONGO_PASS@mongo1:27017,mongo2:27017,mongo3:27017/?replicaSet=rs0&authSource=admin" \
            --db="$DATABASE_NAME" \
            --collection="$COLLECTION_NAME" \
            "/tmp/$(basename "$bson_file")" \
            --drop 2>&1

        if [ $? -eq 0 ]; then
            echo -e "${GREEN}   ✅ $COLLECTION_NAME importé avec succès${NC}"
            SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
        else
            echo -e "${RED}   ❌ Erreur lors de l'import de $COLLECTION_NAME${NC}"
            FAILED_COUNT=$((FAILED_COUNT + 1))
        fi

        # Nettoyer le fichier temporaire
        docker exec mongo_rs0 rm -f "/tmp/$(basename "$bson_file")"
        echo ""
    fi
done

echo -e "${BLUE}═══════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}   📊 Résumé de l'importation${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}✅ Réussis: $SUCCESS_COUNT${NC}"
if [ $FAILED_COUNT -gt 0 ]; then
    echo -e "${RED}❌ Échoués: $FAILED_COUNT${NC}"
fi
echo ""

# Afficher les collections dans la base de données
echo -e "${BLUE}📋 Collections dans la base '$DATABASE_NAME':${NC}"
docker exec mongo_rs0 mongosh \
    "mongodb://$MONGO_USER:$MONGO_PASS@mongo1:27017,mongo2:27017,mongo3:27017/?replicaSet=rs0&authSource=admin" \
    --eval "use $DATABASE_NAME; db.getCollectionNames()" \
    --quiet

echo ""
echo -e "${GREEN}✅ Importation terminée!${NC}"
echo ""
echo -e "${BLUE}🌐 Vous pouvez maintenant visualiser vos données sur:${NC}"
echo -e "   http://localhost:8095"