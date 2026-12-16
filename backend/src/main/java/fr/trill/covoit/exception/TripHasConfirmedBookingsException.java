package fr.trill.covoit.exception;

public class TripHasConfirmedBookingsException extends RuntimeException {
    public TripHasConfirmedBookingsException() {
        super("Ce trajet a une réservation confirmé.");
    }
}