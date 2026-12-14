<?php

namespace App\State;

use ApiPlatform\State\ProcessorInterface;
use ApiPlatform\Metadata\Operation;
use App\Entity\User;
use Symfony\Component\PasswordHasher\Hasher\UserPasswordHasherInterface;

// Appelé par API Platform pour POST, PUT et PATCH sur /api/users (voir User.php).
// Rôle : hacher le mot de passe avant l'enregistrement, pour qu'il ne soit
// jamais stocké en clair, que ce soit à l'inscription ou lors d'une modification.
class UserStateProcessor implements ProcessorInterface
{
    public function __construct(
        private ProcessorInterface $persistProcessor,
        private UserPasswordHasherInterface $passwordHasher,
    ) {
    }

    public function process(mixed $data, Operation $operation, array $uriVariables = [], array $context = []): mixed
    {
        // Un nouveau mot de passe a été envoyé (champ JSON « password ») ?
        // Sinon (ex. PATCH qui change seulement le nom), on garde le hash actuel.
        if ($data instanceof User && $data->getPlainPassword()) {
            $data->setPassword(
                $this->passwordHasher->hashPassword($data, $data->getPlainPassword())
            );
            // on efface le mot de passe en clair de la mémoire
            $data->setPlainPassword(null);
        }

        // puis on laisse API Platform enregistrer l'utilisateur avec Doctrine
        return $this->persistProcessor->process($data, $operation, $uriVariables, $context);
    }
}
