package rodrigo.ucsal.dev.billingplatform.customers.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import rodrigo.ucsal.dev.billingplatform.customers.model.Customer;

import java.util.Optional;
import java.util.UUID;

public interface CustomerRepository extends JpaRepository<Customer, UUID> {
    boolean existsByEmail(String email);
    Optional<Customer> findByEmail(String email);
}
