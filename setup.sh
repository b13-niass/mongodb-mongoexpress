#!/bin/bash

# Créer la structure de dossiers
mkdir -p scripts/mongo

# Générer le keyfile pour l'authentification du replica set
openssl rand -base64 756 > scripts/mongo/rs_keyfile
chmod 400 scripts/mongo/rs_keyfile
sudo chown 999:999 scripts/mongo/rs_keyfile

# Créer le fichier init.js (optionnel - pour créer un utilisateur custom)
cat > scripts/mongo/init.js << 'EOF'
// Ce script s'exécute automatiquement au premier démarrage
db = db.getSiblingDB(process.env.MONGO_INITDB_DATABASE || 'test');

// Créer un utilisateur pour la base de données
if (process.env.DB_USERNAME && process.env.DB_PASSWORD) {
  db.createUser({
    user: process.env.DB_USERNAME,
    pwd: process.env.DB_PASSWORD,
    roles: [
      {
        role: 'readWrite',
        db: process.env.MONGO_INITDB_DATABASE || 'test'
      }
    ]
  });
  print('User created successfully');
}
EOF

echo "✅ Configuration terminée !"
echo ""
echo "Pour démarrer les services :"
echo "  docker-compose up -d"
echo ""
echo "Pour vérifier le statut du replica set :"
echo "  docker exec mongo_rs0 mongosh -u admin -p secret123 --authenticationDatabase admin --eval 'rs.status()'"
echo ""
echo "Connexion string pour votre application :"
echo "  mongodb://admin:secret123@localhost:27017,localhost:27018,localhost:27019/?replicaSet=rs0&authSource=admin"
echo ""
echo "Mongo Express UI :"
echo "  http://localhost:8095 (admin / admin123)"