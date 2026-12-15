<?php

namespace App\DataFixtures;

use Doctrine\Bundle\FixturesBundle\Fixture;
use Doctrine\Persistence\ObjectManager;
use Faker\Factory;
use App\Entity\User;
use Symfony\Component\PasswordHasher\Hasher\UserPasswordHasherInterface;
use Symfony\Component\String\Slugger\AsciiSlugger;

class UserFixtures extends Fixture
{
    // Comptes de démonstration pour le jury (mots de passe de test, conformes à la règle des 12 caractères)
    public const MDP_JURY1 = 'JuryForum#2026A';
    public const MDP_JURY2 = 'JuryForum#2026B';

    private $faker;
    private $passwordHasher;

    public function __construct(UserPasswordHasherInterface $passwordHasher)
    {
        $this->faker = Factory::create("fr_FR");
        $this->passwordHasher = $passwordHasher;
    }

    public function load(ObjectManager $manager): void
    {
        $slugger = new AsciiSlugger();
        for ($i = 0; $i < 10; $i++) {
            $user = new User();
            $user->setNom($this->faker->lastName())
                ->setPrenom($this->faker->firstName())
                ->setEmail(strtolower($user->getPrenom()) . '.' . strtolower($user->getNom()) . '@' . $this->faker->freeEmailDomain())
                ->setPassword($this->passwordHasher->hashPassword($user, (string) $slugger->slug(strtolower($user->getPrenom()))))
                ->setDateInscription($this->faker->dateTimeThisYear());
            $this->addReference('user' . $i, $user);
            $manager->persist($user);
        }

        // Deux comptes fixes, faciles à donner au jury
        $comptes = [
            ['jury1', 'jury1@test.fr', 'Jury', 'Un', self::MDP_JURY1],
            ['jury2', 'jury2@test.fr', 'Jury', 'Deux', self::MDP_JURY2],
        ];
        foreach ($comptes as [$reference, $email, $prenom, $nom, $mdp]) {
            $user = new User();
            $user->setEmail($email)
                ->setPrenom($prenom)
                ->setNom($nom)
                ->setPassword($this->passwordHasher->hashPassword($user, $mdp));
            $this->addReference($reference, $user);
            $manager->persist($user);
        }

        $manager->flush();
    }
}
