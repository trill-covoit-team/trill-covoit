package fr.trill.covoit.exception;

public class InvalidTripLocationsException extends RuntimeException {

    public InvalidTripLocationsException() {
        super("Le départ et l'arrivée doivent être distants d'au moins 0,1 km.");
    }
}
