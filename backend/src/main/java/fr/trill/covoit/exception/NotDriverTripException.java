package fr.trill.covoit.exception;

public class NotDriverTripException extends RuntimeException {
    public NotDriverTripException() {
        super("Le trajet ne peut être modifié que par son conducteur.");
    }
}
